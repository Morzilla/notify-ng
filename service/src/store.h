// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QJsonArray>
#include <QJsonObject>
#include <QList>
#include <QMap>
#include <QString>

#include <functional>

// What is kept, and for how long
struct Rules {
    int days = 14; // memories
    int solvedHours = 24; // what is solved, before it is a memory (0: until it is taken away)
    bool keepText = false; // the text of messages and mail
    bool keepSilent = true; // what came during "do not disturb"
    // The text of a message he pins or puts off: "yes", "no", or "ask" as long as he was not asked (then nothing is written)
    QString keepChosen = QStringLiteral("ask");
    void load();
    void save() const;
    QJsonObject toJson() const;
};

// What he said of single programs, in the same file as the rules (an earlier ng-notifyd leaves it there). A program is its desktop
// file's name, or its notifyrc's, or what it calls itself (see NgSort::programOf in cpp/ngsort.h)
struct Programs {
    static constexpr int Most = 300;
    // "program" or "program|event" -> the category it belongs to
    QMap<QString, QString> categories;
    struct Silence {
        QString name;
        qint64 until = 0;
    };
    // without popups until a moment
    QMap<QString, Silence> silenced;
    void load();
    void save() const;
};

// The entries, on the disk after every change (~/.local/state/ng-notify/history.json, readable by the user alone).
//
// An entry: id, group (chat, system, file), state (open, eased, solved, untilRestart, unknown, past, ignored: kept to be
// quiet about it; hushed: it was ignored and went well, kept only for its keys: what was told of it is not news again), created, updated (ms),
// count, keys (the notifications it stands for: "session:number"); a notification's own: app, rc, event, appName, icon, title,
// hint (the category the program gave), site (it is a web site's), text, urls, silent, failed, private (no text on the disk, as for a chat), acts (it had buttons),
// shots (captures of Spectacle's told as one: the moment of each, {t: ms, k: its key}, the latest last, MostShots at most); a thing that is followed: watch (inotify, updates, disk, battery) and what its watcher puts there.
//
// What he does with one. The state stays what it was, so that an earlier ng-notifyd reads the same file, and has them as memories:
//   pinned: true           at the top; neither age nor "clear" takes it
//   until: ms              put off until then; the same. When it comes: back: ms (when it came back, or was told: its place in the timeline, and its age)
//                          and ring: true, until the panel has taken it on itself to say so (Ring)
//   bell: key              the notification that said it was back
//   kept: true             the text of a private one is here because he pinned or put it off, and goes with that
// A code to log in with is never written, in none of them: a dot stands for each of its digits (codes.h).
class Store
{
public:
    static constexpr int Most = 500;
    static constexpr int MostPinned = 20;
    static constexpr int MostPutOff = 50;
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
    int count(QLatin1StringView field) const;
    void toFront(const QString &id);

    static bool isOpen(const QJsonObject &entry);
    // he pinned it or put it off: nothing but he himself takes it away
    static bool isChosen(const QJsonObject &entry);

private:
    QList<QJsonObject> m_entries;
};
