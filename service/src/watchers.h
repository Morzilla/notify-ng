// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QJsonObject>
#include <QList>
#include <QString>

// How a thing stands now: read from the system itself, not from what was notified about it.
struct Reading {
    QString watch; // inotify, updates, disk, battery
    QString thing; // which one: the folder of a disk, the path of a battery
    bool known = true; // it could be read
    bool wrong = false; // it is something to tell the user
    bool solved = false; // what was wrong is over for good (not only better)
    bool lasting = true; // and it stays so after a restart
    QJsonObject facts; // value, limit, name, ...
};

namespace Watchers
{
// Everything that can be followed, as it is now. @p before: the entry open for a thing, to know what "solved" means for it
Reading inotify(const QJsonObject &before);
Reading updates(const QJsonObject &before);
QList<Reading> disks();
QList<Reading> batteries();

// The watcher a notification belongs to ("" for none)
QString watcherOf(const QString &rc, const QString &event);
}
