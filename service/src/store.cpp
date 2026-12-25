// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#include "store.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QUuid>

#include <algorithm>

using namespace Qt::StringLiterals;

static QString rulesFile()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + "/ngnotifyrc"_L1;
}

void Rules::load()
{
    const QSettings file(rulesFile(), QSettings::IniFormat);
    days = qBound(1, file.value("History/Days", days).toInt(), 90);
    solvedHours = qBound(0, file.value("History/SolvedHours", solvedHours).toInt(), 24 * 90);
    keepText = file.value("History/KeepText", keepText).toBool();
    keepSilent = file.value("History/KeepSilent", keepSilent).toBool();
}

void Rules::save() const
{
    QSettings file(rulesFile(), QSettings::IniFormat);
    file.setValue("History/Days", days);
    file.setValue("History/SolvedHours", solvedHours);
    file.setValue("History/KeepText", keepText);
    file.setValue("History/KeepSilent", keepSilent);
}

QJsonObject Rules::toJson() const
{
    return {{"days"_L1, days}, {"solvedHours"_L1, solvedHours}, {"keepText"_L1, keepText}, {"keepSilent"_L1, keepSilent}};
}

static QString folder()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation) + "/ng-notify"_L1;
}

void Store::load()
{
    m_entries.clear();
    QFile file(folder() + "/history.json"_L1);
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    QJsonParseError error;
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &error);
    if (!document.isArray()) {
        // (kept beside, not written over: it may still be read by hand)
        qWarning("ng-notifyd: the history cannot be read (%s), a new one is begun", qPrintable(error.errorString()));
        file.close();
        QFile::remove(folder() + "/history.unread.json"_L1);
        QFile::rename(folder() + "/history.json"_L1, folder() + "/history.unread.json"_L1);
        return;
    }
    const QJsonArray list = document.array();
    for (const QJsonValue &value : list) {
        const QJsonObject entry = value.toObject();
        if (!entry.value("id"_L1).toString().isEmpty()) {
            m_entries.append(entry);
        }
    }
}

void Store::saveNow()
{
    const QString place = folder();
    QDir().mkpath(place);
    QFile::setPermissions(place, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    QSaveFile file(place + "/history.json"_L1);
    if (!file.open(QIODevice::WriteOnly)) {
        qWarning("ng-notifyd: the history cannot be written: %s", qPrintable(file.errorString()));
        return;
    }
    file.setPermissions(QFile::ReadOwner | QFile::WriteOwner);
    file.write(QJsonDocument(all()).toJson(QJsonDocument::Compact));
    if (!file.commit()) {
        qWarning("ng-notifyd: the history cannot be written: %s", qPrintable(file.errorString()));
    }
}

QJsonArray Store::all() const
{
    QJsonArray list;
    for (const QJsonObject &entry : m_entries) {
        list.append(entry);
    }
    return list;
}

QJsonObject *Store::byId(const QString &id)
{
    const auto it = std::find_if(m_entries.begin(), m_entries.end(), [&](const QJsonObject &entry) {
        return entry.value("id"_L1).toString() == id;
    });
    return it == m_entries.end() ? nullptr : &*it;
}

QJsonObject *Store::byKey(const QString &key)
{
    const auto it = std::find_if(m_entries.begin(), m_entries.end(), [&](const QJsonObject &entry) {
        return entry.value("keys"_L1).toArray().contains(key);
    });
    return it == m_entries.end() ? nullptr : &*it;
}

QJsonObject *Store::byThing(const QString &watch, const QString &thing)
{
    const auto it = std::find_if(m_entries.begin(), m_entries.end(), [&](const QJsonObject &entry) {
        return entry.value("watch"_L1).toString() == watch && entry.value("thing"_L1).toString() == thing && entry.value("state"_L1).toString() != "past"_L1
            && entry.value("state"_L1).toString() != "hushed"_L1;
    });
    return it == m_entries.end() ? nullptr : &*it;
}

QJsonObject *Store::add(QJsonObject entry)
{
    entry.insert("id"_L1, QUuid::createUuid().toString(QUuid::Id128));
    m_entries.prepend(entry);
    // (what is open is never dropped for being old)
    for (int i = m_entries.size() - 1; m_entries.size() > Most && i > 0; --i) {
        if (!isOpen(m_entries.at(i)) && m_entries.at(i).value("state"_L1).toString() != "ignored"_L1) {
            m_entries.removeAt(i);
        }
    }
    return &m_entries.first();
}

void Store::forEach(const std::function<void(QJsonObject &)> &change)
{
    for (QJsonObject &entry : m_entries) {
        change(entry);
    }
}

bool Store::remove(const QString &id)
{
    return m_entries.removeIf([&](const QJsonObject &entry) {
        return entry.value("id"_L1).toString() == id;
    }) > 0;
}

bool Store::clear()
{
    return m_entries.removeIf([](const QJsonObject &entry) {
        const QString state = entry.value("state"_L1).toString();
        return !isOpen(entry) && state != "ignored"_L1 && state != "hushed"_L1;
    }) > 0;
}

bool Store::isOpen(const QJsonObject &entry)
{
    const QString state = entry.value("state"_L1).toString();
    return state == "open"_L1 || state == "eased"_L1 || state == "unknown"_L1;
}

bool Store::anyOpen() const
{
    return std::any_of(m_entries.begin(), m_entries.end(), isOpen);
}

bool Store::age(const Rules &rules, qint64 now)
{
    bool changed = false;
    if (rules.solvedHours > 0) {
        for (QJsonObject &entry : m_entries) {
            const QString state = entry.value("state"_L1).toString();
            if ((state == "solved"_L1 || state == "untilRestart"_L1) && now - entry.value("solvedAt"_L1).toInteger() > rules.solvedHours * 3600000LL) {
                entry.insert("state"_L1, "past"_L1);
                changed = true;
            }
        }
    }
    const qint64 oldest = now - rules.days * 86400000LL;
    changed |= m_entries.removeIf([&](const QJsonObject &entry) {
        const QString state = entry.value("state"_L1).toString();
        return (state == "past"_L1 || state == "hushed"_L1) && entry.value("updated"_L1).toInteger() < oldest;
    }) > 0;
    return changed;
}
