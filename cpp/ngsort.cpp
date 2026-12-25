/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "ngsort.h"

#include <algorithm>

using namespace Qt::StringLiterals;

namespace NgSort
{

// KDE's own events (/usr/share/knotifications6): the surest. The first that fits; "*" at the end: whatever goes on, "" any event
struct Event {
    QLatin1StringView rc, event, category;
};
static constexpr Event s_events[] = {
    {"kdeconnect"_L1, "callReceived"_L1, "messages"_L1},
    {"kdeconnect"_L1, "missedCall"_L1, "messages"_L1},
    {"kdeconnect"_L1, "textShareReceived"_L1, "messages"_L1},
    {"neochat"_L1, ""_L1, "messages"_L1},
    {"akonadi_google_resource"_L1, ""_L1, "system"_L1},
    {"akonadi_*"_L1, ""_L1, "mail"_L1},
    {"kmail2"_L1, ""_L1, "mail"_L1},
    {"kontact"_L1, ""_L1, "mail"_L1},
    {"kalendarac"_L1, ""_L1, "calendar"_L1},
    {"spectacle"_L1, ""_L1, "files"_L1},
    {"kamoso"_L1, "photoTaken"_L1, "files"_L1},
    {"bluedevil"_L1, "IncomingFile"_L1, "files"_L1},
    {"discoverabstractnotifier"_L1, ""_L1, "jobs"_L1},
    {"konsole"_L1, "Bell*"_L1, "system"_L1},
    {"konsole"_L1, ""_L1, "jobs"_L1},
    {"plasma_applet_timer"_L1, ""_L1, "jobs"_L1},
    // (its desktop file can be the crashed program's)
    {"drkonqi*"_L1, ""_L1, "system"_L1},
};

// What the program said it is, by its beginning (the freedesktop list)
struct Hint {
    QLatin1StringView begins, category;
};
static constexpr Hint s_hints[] = {
    {"im"_L1, "messages"_L1},
    {"call"_L1, "messages"_L1},
    {"presence"_L1, "messages"_L1},
    {"email"_L1, "mail"_L1},
    {"transfer"_L1, "files"_L1},
    {"device"_L1, "system"_L1},
    {"network"_L1, "system"_L1},
};

// Programs whose desktop file does not say it, or says something else (in small letters)
static constexpr Hint s_programs[] = {
    {"org.telegram.desktop"_L1, "messages"_L1},
    {"slack"_L1, "messages"_L1},
    {"com.slack.slack"_L1, "messages"_L1},
    {"discord"_L1, "messages"_L1},
    {"com.discordapp.discord"_L1, "messages"_L1},
    {"signal-desktop"_L1, "messages"_L1},
    {"org.signal.signal"_L1, "messages"_L1},
    {"teams-for-linux"_L1, "messages"_L1},
    {"com.github.ismaelmartinez.teams_for_linux"_L1, "messages"_L1},
    {"org.mozilla.thunderbird"_L1, "mail"_L1},
    {"thunderbird"_L1, "mail"_L1},
    {"eu.betterbird.betterbird"_L1, "mail"_L1},
    {"org.gnome.evolution"_L1, "mail"_L1},
    {"org.gnome.geary"_L1, "mail"_L1},
    {"org.kde.kmail2"_L1, "mail"_L1},
    {"org.kde.discover"_L1, "jobs"_L1},
    {"org.kde.discover.notifier"_L1, "jobs"_L1},
    {"org.gnome.software"_L1, "jobs"_L1},
    {"org.kde.kclock"_L1, "jobs"_L1},
    {"org.kde.kalendarac"_L1, "calendar"_L1},
};

// Categories of the desktop files. Mail comes first: such programs often do a chat and a calendar too
static constexpr Hint s_kinds[] = {
    {"Email"_L1, "mail"_L1},
    {"InstantMessaging"_L1, "messages"_L1},
    {"Chat"_L1, "messages"_L1},
    {"IRCClient"_L1, "messages"_L1},
    {"VideoConference"_L1, "messages"_L1},
    {"Calendar"_L1, "calendar"_L1},
    {"FileTransfer"_L1, "files"_L1},
    {"P2P"_L1, "files"_L1},
    {"PackageManager"_L1, "jobs"_L1},
    // (what runs in it is done)
    {"TerminalEmulator"_L1, "jobs"_L1},
};

static bool fits(QLatin1StringView pattern, const QString &text)
{
    return pattern.isEmpty() || (pattern.endsWith('*'_L1) ? text.startsWith(pattern.chopped(1)) : text == pattern);
}

QStringList categories()
{
    return {u"messages"_s, u"mail"_s, u"files"_s, u"calendar"_s, u"jobs"_s, u"system"_s, u"web"_s};
}

QString programOf(const QString &app, const QString &rc, const QString &appName)
{
    return (!app.isEmpty() ? app : !rc.isEmpty() ? rc : appName).left(200);
}

QString categoryOf(const Facts &facts, const QMap<QString, QString> &corrections)
{
    if (const QString program = programOf(facts.app, facts.rc, facts.appName); !program.isEmpty()) {
        for (const QString &key : {QString(program + u'|' + facts.event), program}) {
            // (one of a later version that is not known here does not count)
            if (const QString category = corrections.value(key); categories().contains(category)) {
                return category;
            }
        }
    }
    if (!facts.watch.isEmpty()) {
        return facts.watch == "updates"_L1 ? u"jobs"_s : u"system"_s;
    }
    if (facts.isJob) {
        return u"files"_s;
    }
    if (!facts.rc.isEmpty()) {
        for (const Event &one : s_events) {
            if (fits(one.rc, facts.rc) && fits(one.event, facts.event)) {
                return one.category;
            }
        }
    }
    if (!facts.hint.isEmpty()) {
        for (const Hint &one : s_hints) {
            if (facts.hint.startsWith(one.begins) && (facts.hint.size() == one.begins.size() || facts.hint.at(one.begins.size()) == u'.')) {
                return one.category;
            }
        }
    }
    // (a file that came in a chat is a message first: such a one is of the group "chat")
    if (facts.group == "file"_L1) {
        return u"files"_s;
    }
    const QString app = facts.app.toLower();
    for (const Hint &one : s_programs) {
        if (app == one.begins) {
            return one.category;
        }
    }
    for (const Hint &one : s_kinds) {
        if (facts.kinds.contains(one.begins)) {
            return one.category;
        }
    }
    if (facts.isSite || (facts.isPrivate && facts.kinds.contains("WebBrowser"_L1))) {
        return u"web"_s;
    }
    // (its program is no longer there)
    return facts.group == "chat"_L1 ? u"messages"_s : u"system"_s;
}

QList<Moment> moments(const QDateTime &now)
{
    const QDate today = now.date();
    QList<Moment> list{{u"hour"_s, now.addSecs(3600)}};
    if (now.time() < QTime(5, 0)) {
        list.append({u"today"_s, QDateTime(today, QTime(9, 0))});
        list.append({u"evening"_s, QDateTime(today, QTime(20, 0))});
        return list;
    }
    // (not where "in an hour" is already)
    if (now.time() < QTime(18, 30)) {
        list.append({u"evening"_s, QDateTime(today, QTime(20, 0))});
    } else if (now.time() < QTime(21, 15)) {
        list.append({u"evening"_s, QDateTime(today, QTime(22, 30))});
    }
    list.append({u"morning"_s, QDateTime(today.addDays(1), QTime(9, 0))});
    return list;
}

static QString plain(const QString &text)
{
    QString only;
    const QString parts = text.normalized(QString::NormalizationForm_KD);
    for (const QChar c : parts) {
        if (!c.isMark()) {
            only.append(c);
        }
    }
    return only.toCaseFolded();
}

bool matches(const QString &asked, const QString &text)
{
    const QString all = plain(text);
    const QStringList words = plain(asked).split(u' ', Qt::SkipEmptyParts);
    return std::ranges::all_of(words, [&](const QString &word) {
        return all.contains(word);
    });
}

} // namespace NgSort
