/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#pragma once

#include <QDateTime>
#include <QList>
#include <QMap>
#include <QString>
#include <QStringList>

// The category a notification belongs to, for the filters of the column. It is found when it is shown and is not on the disk, so
// that what he corrects is true of the old ones too. It has nothing to do with what is private, or with what is told as one: that is
// the `group`, which stays what it was. (Nothing here asks the system: see tests/unit)
namespace NgSort
{

struct Facts {
    QString app = {}; // the desktop file's name
    QString rc = {}; // the notifyrc's
    QString event = {};
    QString appName = {};
    QString hint = {}; // the category the program gave: im.received, email.arrived...
    QString group = {}; // chat, file, system
    QString watch = {}; // what ng-notifyd follows: inotify, updates, disk, battery
    bool isJob = false;
    bool isPrivate = false;
    bool isSite = false; // it says it is a web site's
    QStringList kinds = {}; // Categories of the desktop file
};

// messages, mail, files, calendar, jobs, system, web: in the order in which they are shown
QStringList categories();
// @p corrections: "program" or "program|event" -> category. What nobody knows is "system"
QString categoryOf(const Facts &facts, const QMap<QString, QString> &corrections = {});
// by which a program is known in the corrections and in the silence; "" for what no program told
QString programOf(const QString &app, const QString &rc, const QString &appName);

// When a notification can come back: in an hour ("hour"), this evening ("evening", at 20:00, late in the day at 22:30, later not
// at all), tomorrow at 9:00 ("morning"; after midnight it is "today", the morning that is coming)
struct Moment {
    QString id;
    QDateTime at;
};
QList<Moment> moments(const QDateTime &now);

// Each word of @p asked is somewhere in @p text, whatever the capitals and the accents
bool matches(const QString &asked, const QString &text);

} // namespace NgSort
