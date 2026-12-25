// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QList>
#include <QString>

#include <functional>

// What is kept, and for how long
struct Rules {
    int days = 14; // memories
    int solvedHours = 24; // what is solved, before it is a memory (0: until it is taken away)
    bool keepText = false; // the text of messages and mail
    bool keepSilent = true; // what came during "do not disturb"
    void load();
    void save() const;
    QJsonObject toJson() const;
};

// The entries, on the disk after every change (~/.local/state/ng-notify/history.json, readable by the user alone).
//
// An entry: id, group (chat, system, file), state (open, eased, solved, untilRestart, unknown, past, ignored: kept to be
// quiet about it; hushed: it was ignored and went well, kept only for its keys: what was told of it is not news again), created, updated (ms),
// count, keys (the notifications it stands for: "session:number"); a notification's own: app, rc, event, appName, icon, title,
// text, urls, silent, failed, private (no text on the disk, as for a chat), acts (it had buttons),
// shots (captures of Spectacle's told as one: the moment of each, {t: ms, k: its key}, the latest last, MostShots at most); a thing that is followed: watch (inotify, updates, disk, battery) and what its watcher puts there.
class Store
{
public:
    static constexpr int Most = 500;
    static constexpr int MostShots = 100;

    void load();
    void saveNow();
    QJsonArray all() const;

    QJsonObject *byId(const QString &id);
    QJsonObject *byKey(const QString &key);
    // the entry of a watched thing that is not over yet (solved ones included, until they are a memory)
    QJsonObject *byThing(const QString &watch, const QString &thing);
    QJsonObject *add(QJsonObject entry);
    void forEach(const std::function<void(QJsonObject &)> &change);
    bool remove(const QString &id);
    bool clear();
    // solved ones become memories, old memories go; true if something changed
    bool age(const Rules &rules, qint64 now);
    bool anyOpen() const;

    static bool isOpen(const QJsonObject &entry);

private:
    QList<QJsonObject> m_entries;
};
