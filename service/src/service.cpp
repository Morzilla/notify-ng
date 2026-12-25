// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#include "service.h"

#include <KAuth/Action>
#include <KAuth/ExecuteJob>

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVariant>
#include <QDateTime>
#include <QFile>
#include <QJsonDocument>
#include <QSet>

using namespace Qt::StringLiterals;

static qint64 nowMs()
{
    return QDateTime::currentMSecsSinceEpoch();
}

Service::Service(QObject *parent)
    : QObject(parent)
{
    m_rules.load();
    m_store.load();
    if (m_store.age(m_rules, nowMs())) {
        m_store.saveNow();
    }
    // what is open is looked at now and then; with nothing open the service goes after two quiet minutes
    m_poll.setInterval(60 * 1000);
    connect(&m_poll, &QTimer::timeout, this, [this] {
        if (look()) {
            changed();
        }
        rest();
    });
    m_idle.setSingleShot(true);
    m_idle.setInterval(2 * 60 * 1000);
    connect(&m_idle, &QTimer::timeout, this, [this] {
        if (m_acting == 0 && !m_store.anyOpen()) {
            QCoreApplication::quit();
        }
    });
    // several changes at once are told once
    m_tell.setSingleShot(true);
    m_tell.setInterval(30);
    connect(&m_tell, &QTimer::timeout, this, [this] {
        Q_EMIT Changed(told());
    });
    rest();
}

void Service::rest()
{
    m_idle.start();
    if (m_store.anyOpen()) {
        if (!m_poll.isActive()) {
            m_poll.start();
        }
    } else {
        m_poll.stop();
    }
}

void Service::changed()
{
    m_store.saveNow();
    m_tell.start();
}

QString Service::told() const
{
    QJsonArray shown;
    const QJsonArray all = m_store.all();
    for (const QJsonValue &entry : all) {
        shown.append(entry);
    }
    return QString::fromUtf8(QJsonDocument(QJsonObject{{"entries"_L1, shown}, {"rules"_L1, m_rules.toJson()}}).toJson(QJsonDocument::Compact));
}

QString Service::List()
{
    rest();
    return told();
}

void Service::Refresh()
{
    bool different = m_store.age(m_rules, nowMs());
    different |= look();
    if (different) {
        changed();
    }
    rest();
}

bool Service::look()
{
    const qint64 now = nowMs();
    bool different = false;
    const auto open = [this](const QString &watch) {
        const QJsonObject *entry = m_store.byThing(watch, QString());
        return entry ? *entry : QJsonObject();
    };
    different |= settle(Watchers::inotify(open(u"inotify"_s)), now);
    different |= settle(Watchers::updates(open(u"updates"_s)), now);
    const QList<Reading> disks = Watchers::disks();
    for (const Reading &reading : disks) {
        different |= settle(reading, now);
    }
    const QList<Reading> batteries = Watchers::batteries();
    QSet<QString> there;
    for (const Reading &reading : batteries) {
        there.insert(reading.thing);
        different |= settle(reading, now);
    }
    // an accessory that is switched off or gone: its last value is only a memory
    const QJsonArray all = m_store.all();
    for (const QJsonValue &value : all) {
        const QJsonObject entry = value.toObject();
        if (entry.value("watch"_L1) == "battery"_L1 && (Store::isOpen(entry) || entry.value("state"_L1) == "ignored"_L1) && !there.contains(entry.value("thing"_L1).toString())) {
            if (entry.value("state"_L1) == "ignored"_L1) {
                m_store.remove(entry.value("id"_L1).toString());
            } else if (QJsonObject *gone = m_store.byId(entry.value("id"_L1).toString())) {
                gone->insert("state"_L1, "past"_L1);
                gone->insert("updated"_L1, now);
            }
            different = true;
        }
    }
    return different;
}

bool Service::settle(const Reading &reading, qint64 now)
{
    QJsonObject *entry = m_store.byThing(reading.watch, reading.thing);
    if (!entry) {
        if (!reading.known || !reading.wrong) {
            return false;
        }
        entry = m_store.add({{"group"_L1, "system"_L1}, {"watch"_L1, reading.watch}, {"thing"_L1, reading.thing}, {"count"_L1, 1}, {"created"_L1, now}});
    }
    const QJsonObject before = *entry;
    const QString state = entry->value("state"_L1).toString();
    if (state == "ignored"_L1) {
        if (reading.known && !reading.wrong && (reading.solved || reading.watch == "inotify"_L1)) {
            m_store.remove(entry->value("id"_L1).toString());
            return true;
        }
        return false;
    }
    QString next = state;
    const bool over = state == "solved"_L1 || state == "untilRestart"_L1;
    if (!reading.known) {
        next = over ? state : u"unknown"_s;
    } else {
        for (auto it = reading.facts.begin(); it != reading.facts.end(); ++it) {
            entry->insert(it.key(), it.value());
        }
        if (reading.wrong) {
            next = u"open"_s;
            if (state != "open"_L1 && state != "unknown"_L1) {
                // it begins now, also when it had been solved
                entry->insert("limitThen"_L1, reading.facts.value("limit"_L1));
                entry->insert("peak"_L1, 0);
                entry->insert("begun"_L1, now);
                if (!state.isEmpty()) {
                    entry->insert("count"_L1, entry->value("count"_L1).toInt(1) + 1);
                }
            }
            // the worst it has been: for a battery the lowest
            const int value = reading.facts.value("value"_L1).toInt(), peak = entry->value("peak"_L1).toInt();
            if (peak == 0 || (reading.watch == "battery"_L1 ? value < peak : value > peak)) {
                entry->insert("peak"_L1, value);
                entry->insert("peakAt"_L1, now);
            }
        } else if (over) {
            // (a limit raised by hand may be written later, or the other way)
            next = reading.lasting ? u"solved"_s : u"untilRestart"_s;
        } else if (reading.solved) {
            next = reading.lasting ? u"solved"_s : u"untilRestart"_s;
            entry->insert("solvedAt"_L1, now);
        } else {
            next = u"eased"_s;
            // better for a whole day by itself: nothing to say any more
            if (state == "eased"_L1 && now - entry->value("updated"_L1).toInteger() > 86400000LL) {
                next = u"past"_s;
            }
        }
    }
    if (next != state) {
        entry->insert("state"_L1, next);
        entry->insert("updated"_L1, now);
    }
    return *entry != before;
}

void Service::Record(const QString &json)
{
    const QJsonObject said = QJsonDocument::fromJson(json.left(64 * 1024).toUtf8()).object();
    const QString key = said.value("key"_L1).toString(), group = said.value("group"_L1).toString();
    if (key.isEmpty() || (group != "chat"_L1 && group != "file"_L1 && group != "system"_L1)) {
        sendErrorReply(QDBusError::InvalidArgs, u"a JSON object with a key and a group (chat, file or system)"_s);
        return;
    }
    rest();
    if (said.value("silent"_L1).toBool() && !m_rules.keepSilent) {
        return;
    }
    const qint64 now = nowMs();
    QJsonObject *entry = m_store.byKey(key);
    if (!entry) {
        if (const QString watch = Watchers::watcherOf(said.value("rc"_L1).toString(), said.value("event"_L1).toString()); !watch.isEmpty()) {
            look();
            const bool own = said.value("event"_L1).toString() != "lowperipheralbattery"_L1;
            const QJsonArray all = m_store.all();
            for (const QJsonValue &value : all) {
                const QJsonObject one = value.toObject();
                const QString state = one.value("state"_L1).toString();
                if (one.value("watch"_L1) == watch && (state == "open"_L1 || state == "ignored"_L1) && (watch != "battery"_L1 || one.value("own"_L1).toBool() == own)) {
                    entry = m_store.byId(one.value("id"_L1).toString());
                    break;
                }
            }
            if (entry) {
                QJsonArray keys = entry->value("keys"_L1).toArray();
                keys.append(key);
                while (keys.size() > 8) {
                    keys.removeFirst();
                }
                entry->insert("keys"_L1, keys);
                changed();
                rest();
                return;
            }
        }
    } else if (entry->contains("watch"_L1)) {
        if (look()) {
            changed();
        }
        return;
    }

    QJsonObject facts;
    for (const QLatin1StringView name : {"app"_L1, "rc"_L1, "event"_L1, "appName"_L1, "icon"_L1, "title"_L1, "text"_L1, "urls"_L1, "silent"_L1}) {
        if (said.contains(name)) {
            facts.insert(name, said.value(name));
        }
    }
    // (who writes to him and what is not put on the disk, unless he wants it)
    if (group == "chat"_L1 && !m_rules.keepText) {
        facts.remove("text"_L1);
        facts.remove("title"_L1);
        facts.remove("urls"_L1);
    }
    const qint64 created = qBound(now - 86400000LL, said.value("created"_L1).toInteger(now), now);
    if (!entry && group == "system"_L1 && !facts.value("title"_L1).toString().isEmpty()) {
        // the same thing told again is one entry, that says how many times
        const QJsonArray all = m_store.all();
        for (const QJsonValue &value : all) {
            const QJsonObject one = value.toObject();
            if (!one.contains("watch"_L1) && one.value("group"_L1) == group && one.value("title"_L1) == facts.value("title"_L1) && one.value("app"_L1) == facts.value("app"_L1)
                && one.value("rc"_L1) == facts.value("rc"_L1)) {
                entry = m_store.byId(one.value("id"_L1).toString());
                QJsonObject again = *entry;
                m_store.remove(one.value("id"_L1).toString());
                again.insert("count"_L1, again.value("count"_L1).toInt(1) + 1);
                entry = m_store.add(again);
                break;
            }
        }
    }
    if (!entry) {
        entry = m_store.add({{"group"_L1, group}, {"state"_L1, "past"_L1}, {"count"_L1, 1}, {"created"_L1, created}});
    }
    const QJsonObject before = *entry;
    QJsonArray keys = entry->value("keys"_L1).toArray();
    if (!keys.contains(key)) {
        keys.append(key);
        while (keys.size() > 8) {
            keys.removeFirst();
        }
        entry->insert("keys"_L1, keys);
    }
    for (auto it = facts.begin(); it != facts.end(); ++it) {
        entry->insert(it.key(), it.value());
    }
    entry->insert("updated"_L1, created);
    if (*entry != before) {
        changed();
    }
}

void Service::Closed(const QString &key)
{
    rest();
    const QJsonObject *entry = m_store.byKey(key);
    // (closing the popup of something that is followed only hides the popup)
    if (entry && !entry->contains("watch"_L1)) {
        m_store.remove(entry->value("id"_L1).toString());
        changed();
    }
}

void Service::Dismiss(const QString &id)
{
    if (QJsonObject *entry = m_store.byId(id)) {
        if (Store::isOpen(*entry)) {
            entry->insert("state"_L1, "ignored"_L1);
        } else {
            m_store.remove(id);
        }
        changed();
    }
    rest();
}

void Service::Clear()
{
    if (m_store.clear()) {
        changed();
    }
    rest();
}

void Service::SetRule(const QString &name, const QDBusVariant &value)
{
    const QVariant v = value.variant();
    if (name == "days"_L1) {
        m_rules.days = qBound(1, v.toInt(), 90);
    } else if (name == "solvedHours"_L1) {
        m_rules.solvedHours = qBound(0, v.toInt(), 24 * 90);
    } else if (name == "keepText"_L1) {
        m_rules.keepText = v.toBool();
    } else if (name == "keepSilent"_L1) {
        m_rules.keepSilent = v.toBool();
    } else {
        sendErrorReply(QDBusError::InvalidArgs, u"no such rule: "_s + name);
        return;
    }
    m_rules.save();
    m_store.age(m_rules, nowMs());
    changed();
    rest();
}

QString Service::Act(const QString &id, const QString &action)
{
    const QJsonObject *entry = m_store.byId(id);
    if (!entry || action != "raise"_L1 || entry->value("watch"_L1) != "inotify"_L1) {
        sendErrorReply(QDBusError::InvalidArgs, u"no such entry, or it has no such action"_s);
        return QString();
    }
    if (const QString test = qEnvironmentVariable("NG_NOTIFY_TEST"); !test.isEmpty()) {
        QFile file(test + "/inotify"_L1);
        if (file.open(QIODevice::ReadWrite)) {
            const QList<QByteArray> numbers = file.readAll().trimmed().split(' ');
            file.resize(0);
            file.write(numbers.value(0) + ' ' + QByteArray::number(numbers.value(1).toInt() + 128) + " written\n");
        }
        file.close();
        Refresh();
        return u"done"_s;
    }
    // KDE's own way: its helper raises the limit by one step and writes it down (/etc/sysctl.d)
    KAuth::Action raise(u"org.kde.kded.inotify.increaseinstancelimit"_s);
    raise.setHelperId(u"org.kde.kded.inotify"_s);
    raise.setTimeout(5 * 60 * 1000);
    if (!raise.isValid()) {
        return u"failed: KDE's inotify helper is not installed"_s;
    }
    setDelayedReply(true);
    const QDBusMessage asked = message();
    const QDBusConnection bus = connection();
    KAuth::ExecuteJob *job = raise.execute();
    ++m_acting;
    connect(job, &KJob::result, this, [this, job, asked, bus] {
        --m_acting;
        const bool cancelled = job->error() == KAuth::ActionReply::UserCancelledError || job->error() == KAuth::ActionReply::AuthorizationDeniedError;
        bus.send(asked.createReply(job->error() == 0 ? u"done"_s : cancelled ? u"cancelled"_s : "failed: "_L1 + job->errorString()));
        Refresh();
    });
    job->start();
    return QString();
}
