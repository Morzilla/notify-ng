// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#include "service.h"

#include "codes.h"

#include <KAuth/Action>
#include <KAuth/ExecuteJob>

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVariant>
#include <QDateTime>
#include <QFile>
#include <QJsonDocument>

#include <algorithm>
#include <utility>

using namespace Qt::StringLiterals;

// (in a test the clock can be ahead)
static qint64 ahead()
{
    static const QString test = qEnvironmentVariable("NG_NOTIFY_TEST");
    if (test.isEmpty()) {
        return 0;
    }
    QFile file(test + "/clock"_L1);
    return file.open(QIODevice::ReadOnly) ? file.readAll().trimmed().toLongLong() * 1000 : 0;
}

static qint64 nowMs()
{
    return QDateTime::currentMSecsSinceEpoch() + ahead();
}

// A notification's words without a code to log in with (see codes.h). True if there was one
static bool mask(QJsonObject &facts)
{
    const QStringList codes = Codes::written(facts.value("title"_L1).toString(), facts.value("text"_L1).toString());
    if (codes.isEmpty()) {
        return false;
    }
    for (const QLatin1StringView name : {"title"_L1, "text"_L1}) {
        if (facts.contains(name)) {
            facts.insert(name, Codes::masked(facts.value(name).toString(), codes));
        }
    }
    QJsonArray urls;
    const QJsonArray all = facts.value("urls"_L1).toArray();
    for (const QJsonValue &url : all) {
        if (Codes::masked(url.toString(), codes) == url.toString()) {
            urls.append(url);
        }
    }
    if (urls.size() < all.size()) {
        facts.insert("urls"_L1, urls);
    }
    return true;
}

Service::Service(QObject *parent)
    : QObject(parent)
{
    m_rules.load();
    m_store.load();
    m_programs.load();
    bool aged = m_store.age(m_rules, nowMs());
    // (codes that an earlier version wrote)
    m_store.forEach([&aged](QJsonObject &entry) {
        aged = (!entry.contains("watch"_L1) && mask(entry)) || aged;
    });
    connect(&m_alarm, &Alarm::rang, this, &Service::moments);
    // what is open is looked at now and then; with nothing open the service goes after two quiet minutes
    m_poll.setInterval(60 * 1000);
    connect(&m_poll, &QTimer::timeout, this, [this] {
        look();
        rest();
    });
    m_idle.setSingleShot(true);
    m_idle.setInterval(2 * 60 * 1000);
    connect(&m_idle, &QTimer::timeout, this, [this] {
        // (nor while something is to come back, or a program to be heard again)
        if (m_acting == 0 && !m_store.anyOpen() && !m_alarm.isSet()) {
            QCoreApplication::quit();
        }
    });
    // several changes at once are told once
    m_tell.setSingleShot(true);
    m_tell.setInterval(30);
    connect(&m_tell, &QTimer::timeout, this, [this] {
        Q_EMIT Changed(told());
    });
    // while it was not running things went on, and some entries grew old: who has an earlier list hears of it
    changed(aged);
    moments();
    QTimer::singleShot(0, this, &Service::Refresh);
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

void Service::changed(bool save)
{
    if (save) {
        m_store.saveNow();
    }
    m_tell.start();
}

QString Service::told() const
{
    QJsonArray shown;
    const QJsonArray all = m_store.all();
    for (const QJsonValue &entry : all) {
        shown.append(entry);
    }
    QJsonObject categories;
    for (auto it = m_programs.categories.begin(); it != m_programs.categories.end(); ++it) {
        categories.insert(it.key(), it.value());
    }
    QJsonArray silenced;
    for (auto it = m_programs.silenced.begin(); it != m_programs.silenced.end(); ++it) {
        silenced.append(QJsonObject{{"program"_L1, it.key()}, {"name"_L1, it->name}, {"until"_L1, it->until}});
    }
    const QJsonObject list{{"entries"_L1, shown}, {"rules"_L1, m_rules.toJson()}, {"categories"_L1, categories}, {"silenced"_L1, silenced}};
    return QString::fromUtf8(QJsonDocument(list).toJson(QJsonDocument::Compact));
}

QString Service::List()
{
    rest();
    return told();
}

void Service::Refresh()
{
    if (m_store.age(m_rules, nowMs())) {
        changed();
    }
    look();
    moments();
    rest();
}

void Service::look()
{
    const qint64 now = nowMs();
    const auto open = [this](const QString &watch) {
        const QJsonObject *entry = m_store.byThing(watch, QString());
        return entry ? *entry : QJsonObject();
    };
    settle(Watchers::inotify(open(u"inotify"_s)), now);
    settle(Watchers::updates(open(u"updates"_s)), now);
    QSet<QString> there;
    const QList<Reading> disks = Watchers::disks();
    for (const Reading &reading : disks) {
        there.insert(reading.thing);
        settle(reading, now);
    }
    settleGone(u"disk"_s, there, now);
    lookAtBatteries();
}

void Service::lookAtBatteries()
{
    if (m_asking) {
        return;
    }
    m_asking = true;
    Watchers::batteries(this, [this](const std::optional<QList<Reading>> &batteries) {
        m_asking = false;
        // (without an answer everything stays as it was)
        if (batteries) {
            const qint64 now = nowMs();
            QSet<QString> there;
            for (const Reading &reading : *batteries) {
                there.insert(reading.thing);
                if (reading.known) {
                    settle(reading, now);
                }
            }
            settleGone(u"battery"_s, there, now);
        }
        const QList<QJsonObject> waiting = std::exchange(m_waiting, {});
        for (const QJsonObject &said : waiting) {
            record(said);
        }
        rest();
    });
}

// an accessory that is switched off, a disk that is one with another now: the last value is only a memory
void Service::settleGone(const QString &watch, const QSet<QString> &there, qint64 now)
{
    const QJsonArray all = m_store.all();
    for (const QJsonValue &value : all) {
        const QJsonObject entry = value.toObject();
        const QString id = entry.value("id"_L1).toString();
        const bool ignored = entry.value("state"_L1) == "ignored"_L1;
        if (entry.value("watch"_L1) != watch || (!Store::isOpen(entry) && !ignored) || there.contains(entry.value("thing"_L1).toString())) {
            continue;
        }
        if (ignored) {
            hush(id, now);
        } else if (QJsonObject *gone = m_store.byId(id)) {
            gone->insert("state"_L1, "past"_L1);
            gone->insert("updated"_L1, now);
        }
        changed();
    }
}

// What he ignored went well. The notifications of it that Plasma still has are not to be shown as news now
void Service::hush(const QString &id, qint64 now)
{
    QJsonObject *entry = m_store.byId(id);
    if (entry && !entry->value("keys"_L1).toArray().isEmpty()) {
        entry->insert("state"_L1, "hushed"_L1);
        entry->insert("updated"_L1, now);
    } else {
        m_store.remove(id);
    }
}

void Service::settle(const Reading &reading, qint64 now)
{
    QJsonObject *entry = m_store.byThing(reading.watch, reading.thing);
    if (!entry) {
        if (!reading.known || !reading.wrong) {
            return;
        }
        entry = m_store.add({{"group"_L1, "system"_L1}, {"watch"_L1, reading.watch}, {"thing"_L1, reading.thing}, {"count"_L1, 1}, {"created"_L1, now}});
    }
    const QJsonObject before = *entry;
    const QString state = entry->value("state"_L1).toString();
    if (state == "ignored"_L1) {
        if (reading.known && !reading.wrong && (reading.solved || reading.watch == "inotify"_L1)) {
            hush(entry->value("id"_L1).toString(), now);
            changed();
        }
        return;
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
            // it begins now, also when it had been solved (not when it was better only for a while)
            if (state.isEmpty() || over || (state == "eased"_L1 && now - entry->value("updated"_L1).toInteger() > 6 * 3600000LL)) {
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
        } else if (over && reading.facts.contains("limit"_L1) && reading.facts.value("limit"_L1).toInt() <= entry->value("limitThen"_L1).toInt()) {
            // the limit went down again, as after a restart: what solved it is no longer true
            next = u"past"_s;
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
        if (next == "solved"_L1 || next == "untilRestart"_L1 || next == "past"_L1) {
            // (put off, and solved meanwhile: there is nothing left to remind him of)
            entry->remove("until"_L1);
        }
        entry->insert("state"_L1, next);
        entry->insert("updated"_L1, now);
    }
    if (*entry != before) {
        // (numbers alone are read again anyway: not worth writing the disk, least of all one that is full)
        changed(next != state || entry->value("peak"_L1) != before.value("peak"_L1));
    }
}

// A notification as it is kept: what is known of it and nothing else, no longer than it can be shown
static QJsonObject kept(const QJsonObject &said)
{
    QJsonObject facts;
    for (const QLatin1StringView name : {"app"_L1, "rc"_L1, "event"_L1, "appName"_L1, "title"_L1, "hint"_L1}) {
        if (said.value(name).isString()) {
            facts.insert(name, said.value(name).toString().left(300));
        }
    }
    for (const QLatin1StringView name : {"icon"_L1, "text"_L1}) {
        if (said.value(name).isString()) {
            facts.insert(name, said.value(name).toString().left(2000));
        }
    }
    for (const QLatin1StringView name : {"silent"_L1, "failed"_L1, "private"_L1, "acts"_L1}) {
        facts.insert(name, said.value(name).toBool());
    }
    if (said.value("site"_L1).toBool()) {
        facts.insert("site"_L1, true);
    }
    QJsonArray urls;
    const QJsonArray all = said.value("urls"_L1).toArray();
    for (const QJsonValue &url : all) {
        if (const QString text = url.toString(); !text.isEmpty() && text.size() <= 4096 && urls.size() < 20) {
            urls.append(text);
        }
    }
    facts.insert("urls"_L1, urls);
    return facts;
}

// who writes to him and what is not put on the disk, unless he wants it
static void forget(QJsonObject &entry)
{
    for (const QLatin1StringView name : {"title"_L1, "text"_L1, "urls"_L1}) {
        entry.remove(name);
    }
}

static bool isPrivate(const QJsonObject &entry)
{
    return entry.value("group"_L1) == "chat"_L1 || entry.value("private"_L1).toBool();
}

// The same thing told again. The title says what it is only in KDE's own events: others (web sites, calendars) have one title
// for everything, and there the text must be the same too, as where there is a button that could not be reached any more
static bool isSame(const QJsonObject &one, const QJsonObject &facts)
{
    if (one.contains("watch"_L1) || one.value("group"_L1) != "system"_L1 || facts.value("title"_L1).toString().isEmpty()) {
        return false;
    }
    for (const QLatin1StringView name : {"title"_L1, "app"_L1, "rc"_L1}) {
        if (one.value(name).toString() != facts.value(name).toString()) {
            return false;
        }
    }
    return one.value("text"_L1).toString() == facts.value("text"_L1).toString()
        || (!facts.value("rc"_L1).toString().isEmpty() && !one.value("acts"_L1).toBool() && !facts.value("acts"_L1).toBool());
}

// The notifications an entry stands for. (Those of another run of the shell are gone, and their numbers with them)
static void tie(QJsonObject &entry, const QString &key)
{
    const QString run = key.section(u':', 0, 0) + u':';
    QJsonArray keys;
    const QJsonArray had = entry.value("keys"_L1).toArray();
    for (const QJsonValue &one : had) {
        if (one.toString().startsWith(run) && one.toString() != key) {
            keys.append(one);
        }
    }
    keys.append(key);
    while (keys.size() > Store::Most) {
        keys.removeFirst();
    }
    entry.insert("keys"_L1, keys);
}

// A capture of Spectacle's: the same words tell of different pictures, so each keeps its moment, by which its picture is found
static bool isCapture(const QJsonObject &entry)
{
    return entry.value("rc"_L1) == "spectacle"_L1 && entry.value("event"_L1) == "newScreenshotSaved"_L1;
}

// The moments of an entry of @p count captures. (Told before the moments were kept: the first and the last are known)
static QJsonArray shotsOf(const QJsonObject &entry, int count)
{
    QJsonArray shots = entry.value("shots"_L1).toArray();
    if (shots.isEmpty() && count > 0) {
        if (count > 1) {
            shots.append(QJsonObject{{"t"_L1, entry.value("created"_L1)}});
        }
        shots.append(QJsonObject{{"t"_L1, entry.value("updated"_L1)}});
    }
    return shots;
}

static void keepShot(QJsonObject &entry, const QJsonObject &before, const QString &key, qint64 at)
{
    const int count = entry.value("count"_L1).toInt(1) - 1;
    QJsonArray shots = shotsOf(before, count);
    // (an older version counted some and did not keep their moments: the last of them is known)
    if (const qint64 last = before.value("updated"_L1).toInteger(); shots.size() < count && !shots.isEmpty() && shots.last()["t"_L1].toInteger() < last) {
        shots.append(QJsonObject{{"t"_L1, last}});
    }
    const QJsonObject shot{{"k"_L1, key}, {"t"_L1, at}};
    for (qsizetype i = 0; i < shots.size(); ++i) {
        // (or the last of an older version, told again)
        if (shots.at(i)["k"_L1] == key || (shots.at(i)["k"_L1].isUndefined() && shots.at(i)["t"_L1].toInteger() == at)) {
            shots.replace(i, shot);
            entry.insert("shots"_L1, shots);
            return;
        }
    }
    shots.append(shot);
    while (shots.size() > Store::MostShots) {
        shots.removeFirst();
    }
    entry.insert("shots"_L1, shots);
}

static void untie(QJsonObject &entry, const QString &key)
{
    if (QJsonArray shots = entry.value("shots"_L1).toArray(); !shots.isEmpty()) {
        for (qsizetype i = shots.size() - 1; i >= 0; --i) {
            if (shots.at(i)["k"_L1] == key) {
                shots.removeAt(i);
            }
        }
        entry.insert("shots"_L1, shots);
    }
    QJsonArray keys = entry.value("keys"_L1).toArray();
    for (qsizetype i = keys.size() - 1; i >= 0; --i) {
        if (keys.at(i).toString() == key) {
            keys.removeAt(i);
        }
    }
    entry.insert("keys"_L1, keys);
    entry.insert("count"_L1, entry.value("count"_L1).toInt(1) - 1);
}

// Closed is not taken away, for what he pinned or put off: a reply and a button close the notification too
static void untieChosen(QJsonObject &entry, const QString &key)
{
    const QJsonValue count = entry.value("count"_L1), shots = entry.value("shots"_L1);
    untie(entry, key);
    if (entry.value("count"_L1).toInt() < 1) {
        entry.insert("count"_L1, 1);
        if (!shots.isUndefined()) {
            // (the moment by which its picture is found)
            entry.insert("shots"_L1, shots);
        }
    }
    if (entry.value("bell"_L1).toString() == key) {
        // (it only said that the entry is back)
        entry.remove("bell"_L1);
        entry.insert("count"_L1, count);
    }
}

void Service::Record(const QString &json)
{
    const QJsonObject said = QJsonDocument::fromJson(json.toUtf8()).object();
    const QString key = said.value("key"_L1).toString(), group = said.value("group"_L1).toString();
    if (key.isEmpty() || key.size() > 200 || (group != "chat"_L1 && group != "file"_L1 && group != "system"_L1)) {
        sendErrorReply(QDBusError::InvalidArgs, u"a JSON object with a key and a group (chat, file or system)"_s);
        return;
    }
    rest();
    if (said.value("silent"_L1).toBool() && !m_rules.keepSilent) {
        return;
    }
    const QJsonObject *entry = m_store.byKey(key);
    const QString watch = Watchers::watcherOf(said.value("rc"_L1).toString(), said.value("event"_L1).toString());
    if (entry && entry->contains("watch"_L1)) {
        look();
    } else if (!entry && !watch.isEmpty()) {
        look();
        if (watch == "battery"_L1 && m_asking) {
            m_waiting.append(said);
            return;
        }
        record(said);
    } else {
        record(said);
    }
}

void Service::record(const QJsonObject &said)
{
    const QString key = said.value("key"_L1).toString(), group = said.value("group"_L1).toString();
    const qint64 now = nowMs();
    QJsonObject *entry = m_store.byKey(key);
    if (const QString back = said.value("bell"_L1).toString(); !back.isEmpty()) {
        // It says that an entry is back: that is there already, and has its words
        if (QJsonObject *it = m_store.byId(back); it && it->value("bell"_L1).toString() != key) {
            tie(*it, key);
            it->insert("bell"_L1, key);
            changed();
        }
        return;
    }
    if (entry && entry->contains("watch"_L1)) {
        return;
    }
    if (const QString watch = Watchers::watcherOf(said.value("rc"_L1).toString(), said.value("event"_L1).toString()); !entry && !watch.isEmpty()) {
        const bool own = said.value("event"_L1).toString() != "lowperipheralbattery"_L1;
        const QJsonArray all = m_store.all();
        for (const QJsonValue &value : all) {
            const QJsonObject one = value.toObject();
            const QString state = one.value("state"_L1).toString();
            if (one.value("watch"_L1) == watch && (state == "open"_L1 || state == "ignored"_L1) && (watch != "battery"_L1 || one.value("own"_L1).toBool() == own)) {
                tie(*m_store.byId(one.value("id"_L1).toString()), key);
                changed();
                return;
            }
        }
    }

    QJsonObject facts = kept(said);
    facts.insert("group"_L1, group);
    mask(facts);
    const bool secret = isPrivate(facts) && !m_rules.keepText && !(entry && entry->value("kept"_L1).toBool());
    if (secret) {
        forget(facts);
    }
    const qint64 created = qBound(now - 86400000LL, said.value("created"_L1).toInteger(now), now);
    if (entry && entry->value("count"_L1).toInt(1) > 1 && !isSame(*entry, facts)) {
        // one of several was replaced by something else: it is an entry of its own
        untie(*entry, key);
        entry = nullptr;
    }
    if (!entry && group == "system"_L1) {
        // the same thing told again is one entry, that says how many times. (Of one day: yesterday's stays where it was in the timeline)
        const auto dayOf = [](qint64 moment) {
            return QDateTime::fromMSecsSinceEpoch(moment).date();
        };
        const QJsonArray all = m_store.all();
        for (const QJsonValue &value : all) {
            // (what he has put off stays as it is: this one is news)
            if (!value.toObject().contains("until"_L1) && isSame(value.toObject(), facts) && dayOf(value["updated"_L1].toInteger()) == dayOf(created)) {
                QJsonObject again = value.toObject();
                m_store.remove(again.value("id"_L1).toString());
                again.insert("count"_L1, again.value("count"_L1).toInt(1) + 1);
                entry = m_store.add(again);
                break;
            }
        }
    }
    if (!entry) {
        entry = m_store.add({{"state"_L1, "past"_L1}, {"count"_L1, 1}, {"created"_L1, created}});
    }
    const QJsonObject before = *entry;
    tie(*entry, key);
    if (secret) {
        // (also what was kept of it before it was known to be private)
        forget(*entry);
    }
    for (auto it = facts.begin(); it != facts.end(); ++it) {
        entry->insert(it.key(), it.value());
    }
    entry->insert("updated"_L1, created);
    if (isCapture(*entry) && group == "system"_L1) {
        keepShot(*entry, before, key, created);
    }
    if (*entry != before) {
        changed();
    }
}

void Service::Closed(const QString &key)
{
    rest();
    QJsonObject *entry = m_store.byKey(key);
    // (closing the popup of something that is followed only hides the popup)
    if (entry && (Store::isChosen(*entry) || entry->value("bell"_L1).toString() == key)) {
        untieChosen(*entry, key);
        changed();
    } else if (entry && !entry->contains("watch"_L1)) {
        untie(*entry, key);
        if (entry->value("count"_L1).toInt() < 1) {
            m_store.remove(entry->value("id"_L1).toString());
        }
        changed();
    }
}

void Service::Dismiss(const QString &id)
{
    DismissAll({id});
}

void Service::DismissAll(const QStringList &ids)
{
    bool any = false;
    for (const QString &id : ids) {
        if (QJsonObject *entry = m_store.byId(id); entry && entry->value("state"_L1) != "ignored"_L1) {
            if (Store::isOpen(*entry)) {
                entry->insert("state"_L1, "ignored"_L1);
                // (out of sight it must not hold one of the places there are)
                entry->remove("pinned"_L1);
                entry->remove("until"_L1);
            } else {
                m_store.remove(id);
            }
            any = true;
        }
    }
    if (any) {
        changed();
    }
    rest();
}

void Service::Drop(const QString &id, qlonglong at)
{
    rest();
    QJsonObject *entry = m_store.byId(id);
    if (!entry || entry->contains("watch"_L1)) {
        return;
    }
    const int count = entry->value("count"_L1).toInt(1);
    QJsonArray shots = shotsOf(*entry, count), keys = entry->value("keys"_L1).toArray();
    bool latest = false;
    for (qsizetype i = 0; i < shots.size(); ++i) {
        if (shots.at(i)["t"_L1].toInteger() == at) {
            const QString key = shots.at(i)["k"_L1].toString();
            shots.removeAt(i);
            latest = i == shots.size();
            for (qsizetype j = keys.size() - 1; j >= 0; --j) {
                if (keys.at(j).toString() == key) {
                    keys.removeAt(j);
                }
            }
            break;
        }
    }
    entry->insert("shots"_L1, shots);
    entry->insert("keys"_L1, keys);
    entry->insert("count"_L1, count - 1);
    // Without the latest it is as old as the one before. (Of an older version's only the first and the last are known: with the first alone, not when)
    if (!shots.isEmpty() && (shots.size() == count - 1 || (latest && shots.size() > 1))) {
        entry->insert("updated"_L1, shots.last()["t"_L1]);
    }
    if (count <= 1) {
        m_store.remove(id);
    }
    changed();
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
        if (!m_rules.keepText) {
            m_store.forEach([](QJsonObject &entry) {
                if (isPrivate(entry) && !entry.value("kept"_L1).toBool()) {
                    forget(entry);
                }
            });
        }
    } else if (name == "keepSilent"_L1) {
        m_rules.keepSilent = v.toBool();
    } else if (const QString answer = v.toString(); name == "keepChosen"_L1 && (answer == "yes"_L1 || answer == "no"_L1 || answer == "ask"_L1)) {
        m_rules.keepChosen = answer;
        if (answer != "yes"_L1) {
            m_store.forEach([this](QJsonObject &entry) {
                if (entry.contains("kept"_L1)) {
                    entry.remove("kept"_L1);
                    if (!m_rules.keepText) {
                        forget(entry);
                    }
                }
            });
        }
    } else {
        sendErrorReply(QDBusError::InvalidArgs, u"no such rule: "_s + name);
        return;
    }
    m_rules.save();
    m_store.age(m_rules, nowMs());
    changed();
    rest();
}

// --- what he pins, puts off, silences and moves

QJsonObject *Service::find(const QString &which)
{
    QJsonObject *entry = m_store.byId(which);
    entry = entry ? entry : m_store.byKey(which);
    const QString state = entry ? entry->value("state"_L1).toString() : QString();
    return state == "ignored"_L1 || state == "hushed"_L1 ? nullptr : entry;
}

// the words of a private one, if he agreed. (Those of the others are there already)
void Service::keepWords(QJsonObject &entry, const QString &words)
{
    if (words.isEmpty() || m_rules.keepChosen != "yes"_L1 || !isPrivate(entry) || entry.contains("watch"_L1)) {
        return;
    }
    QJsonObject facts = kept(QJsonDocument::fromJson(words.toUtf8()).object());
    if (facts.value("title"_L1).toString().isEmpty() && facts.value("text"_L1).toString().isEmpty()) {
        return;
    }
    mask(facts);
    for (const QLatin1StringView name : {"title"_L1, "text"_L1, "urls"_L1}) {
        entry.insert(name, facts.value(name));
    }
    entry.insert("kept"_L1, true);
}

void Service::letGo(QJsonObject &entry)
{
    if (entry.contains("kept"_L1) && !Store::isChosen(entry) && !entry.contains("back"_L1)) {
        entry.remove("kept"_L1);
        if (!m_rules.keepText) {
            forget(entry);
        }
    }
}

QString Service::Pin(const QString &which, bool on, const QString &words)
{
    rest();
    QJsonObject *entry = find(which);
    if (!entry) {
        return u"gone"_s;
    }
    if (on && !entry->contains("pinned"_L1) && m_store.count("pinned"_L1) >= Store::MostPinned) {
        return u"full"_s;
    }
    const QJsonObject before = *entry;
    if (on) {
        entry->insert("pinned"_L1, true);
        keepWords(*entry, words);
    } else {
        entry->remove("pinned"_L1);
        letGo(*entry);
    }
    if (*entry != before) {
        changed();
    }
    return u"done"_s;
}

QString Service::PutOff(const QString &which, qlonglong until, const QString &words)
{
    QJsonObject *entry = find(which);
    if (!entry) {
        return u"gone"_s;
    }
    const qint64 now = nowMs();
    if (until > 0 && until <= now) {
        return u"past"_s;
    }
    if (until > 0 && !entry->contains("until"_L1) && m_store.count("until"_L1) >= Store::MostPutOff) {
        return u"full"_s;
    }
    const QJsonObject before = *entry;
    if (until > 0) {
        // (a year is as good as never)
        entry->insert("until"_L1, qMin<qint64>(until, now + 366 * 86400000LL));
        entry->remove("ring"_L1);
        keepWords(*entry, words);
    } else {
        entry->remove("until"_L1);
        letGo(*entry);
    }
    if (*entry != before) {
        changed();
    }
    moments();
    rest();
    return u"done"_s;
}

bool Service::Ring(const QString &which)
{
    rest();
    QJsonObject *entry = m_store.byId(which);
    if (!entry || !entry->contains("ring"_L1)) {
        return false;
    }
    entry->remove("ring"_L1);
    // (nobody was there to say so when its time came: it is new to him now)
    entry->insert("back"_L1, nowMs());
    changed();
    return true;
}

// What has come by now, and when to look again
void Service::moments()
{
    const qint64 now = nowMs();
    qint64 next = 0;
    const auto wait = [&next](qint64 moment) {
        next = next == 0 ? moment : qMin(next, moment);
    };
    bool any = false;
    const QJsonArray all = m_store.all();
    for (const QJsonValue &value : all) {
        const qint64 until = value["until"_L1].toInteger();
        if (until > now) {
            wait(until);
        } else if (until > 0) {
            const QString id = value["id"_L1].toString();
            QJsonObject *entry = m_store.byId(id);
            entry->remove("until"_L1);
            entry->insert("back"_L1, now);
            // (what is better meanwhile is only in the list again)
            if (!entry->contains("watch"_L1) || entry->value("state"_L1) == "open"_L1) {
                entry->insert("ring"_L1, true);
            }
            m_store.toFront(id);
            any = true;
        }
    }
    const bool over = m_programs.silenced.removeIf([now](auto it) {
        return it.value().until <= now;
    }) > 0;
    for (const Programs::Silence &silence : std::as_const(m_programs.silenced)) {
        wait(silence.until);
    }
    if (over) {
        m_programs.save();
    }
    if (any || over) {
        changed(any);
    }
    m_alarm.set(next > 0 ? next - ahead() : 0);
}

void Service::Silence(const QString &program, const QString &name, qlonglong until)
{
    const qint64 now = nowMs();
    if (program.isEmpty() || program.size() > 200 || (until > now && m_programs.silenced.size() >= Programs::Most)) {
        sendErrorReply(QDBusError::InvalidArgs, u"no program, or too many of them"_s);
        return;
    }
    if (until > now) {
        m_programs.silenced.insert(program, {name.left(200), qMin<qint64>(until, now + 366 * 86400000LL)});
    } else {
        m_programs.silenced.remove(program);
    }
    m_programs.save();
    changed(false);
    moments();
    rest();
}

void Service::SetCategory(const QString &program, const QString &event, const QString &category)
{
    const bool word = std::ranges::all_of(category, [](QChar c) {
        return c >= u'a' && c <= u'z';
    });
    if (program.isEmpty() || program.size() > 200 || event.size() > 200 || !word || category.size() > 20) {
        sendErrorReply(QDBusError::InvalidArgs, u"no program, or no such category"_s);
        return;
    }
    const QString key = event.isEmpty() ? program : program + u'|' + event;
    if (category.isEmpty()) {
        m_programs.categories.remove(key);
    } else if (m_programs.categories.contains(key) || m_programs.categories.size() < Programs::Most) {
        m_programs.categories.insert(key, category);
    }
    m_programs.save();
    changed(false);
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
