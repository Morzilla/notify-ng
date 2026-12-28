/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#pragma once

#include <QDBusMessage>
#include <QHash>
#include <QMap>
#include <QObject>
#include <QSet>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>
#include <qqmlregistration.h>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

// What the column does with an entry. `entries` are as service/src/store.h says, each with `category`, `program` and `kindKey` added here.
//
// Categories and filters
//   categories             [{id, name, longName}]: messages, mail, files, calendar, jobs, system, web, in that order
//   entry.category         one of those ids. Of a notification Plasma has: its row's `category` (NgRows), found in the same way
//   entry.program          by which its program is corrected and silenced, "" if there is none (a thing that is followed: nothing to offer)
//   entry.kindKey          its event, if it can be corrected alone ("only for this kind"), or ""
//   setCategory(program, event, id)    event "": the whole program. id "": as it was found by itself
//   corrections            {"program" or "program|event": id}: what to put back to undo one
// Pinned, put off (entry.pinned; entry.until, ms; entry.back, ms: when it came back, its place in the timeline is that)
//   @p ref everywhere: the id of an entry, or the key of a row that has none yet
//   @p words: {title, text, urls: [string]} of the row, if it lives; they are written only of a private entry and only if he agreed
//   asksFirst(entry or row.facts)      he has to be asked first whether the words may be on the disk: then setRule("keepChosen", "yes" or
//                          "no"), then pin or putOff. (rules.keepChosen is "ask" until then)
//   pin(ref, on, words)    putOff(ref, until, words); until 0: it is where it was, which is also the undo
//   moments()              [{id: "hour" | "evening" | "morning" | "today", at}]: when it can come back ("today": 9:00, after midnight)
//   refused(ref, why)      "full" (20 pinned, 50 put off), "past", "gone"
//   What is due comes back by itself: NgRows says so with a popup, returned(id) is his click on it
// Silence
//   silence(program, name, until)      unsilence(program)
//   silenced               [{program, name, until}]: nothing of theirs has a popup, but what is critical, jobs and what comes back
//   isSilenced(program)    now
// Words
//   codeIn(title, text)    the code to log in with that is in it, only digits, or "". (On the disk there are dots in its place)
//   copy(text, secret)     secret: the history of the clipboard does not keep it
//   matches(asked, text)   for the search: each word is somewhere in it, whatever the capitals and the accents
//
// Taking away with an undo is in NgRows (remove, undo, commit), as the notifications of Plasma are closed only when it is over.

// NG: the panel's side of the history kept by ng-notifyd (org.ng.Notify1): what arrives is told to it, what it knows is
// here as `entries`. Nothing waits for it: without the service the list shows what Plasma itself has, as before.
class NgHistory : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList entries READ entries NOTIFY changed)
    Q_PROPERTY(QVariantMap rules READ rules NOTIFY changed)
    Q_PROPERTY(QVariantList categories READ categories CONSTANT)
    Q_PROPERTY(QVariantMap corrections READ corrections NOTIFY changed)
    Q_PROPERTY(QVariantList silenced READ silenced NOTIFY changed)
    // the service answers
    Q_PROPERTY(bool there READ there NOTIFY changed)
    // this run of the shell: the numbers of the notifications begin again with every run
    Q_PROPERTY(QString session READ session CONSTANT)

public:
    explicit NgHistory(QObject *parent = nullptr);

    QVariantList entries() const;
    QVariantMap rules() const;
    QVariantList categories() const;
    QVariantMap corrections() const;
    QVariantList silenced() const;
    bool there() const;
    QString session() const;

    Q_INVOKABLE void record(const QVariantMap &notification);
    // the user closed the popup of a notification (for those of a portal nobody else says so)
    Q_INVOKABLE void closed(const QString &notificationId);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void act(const QString &id, const QString &action);
    Q_INVOKABLE void dismiss(const QString &id);
    Q_INVOKABLE void dismissAll(const QStringList &ids);
    // one capture of an entry that stands for several
    Q_INVOKABLE void drop(const QString &id, double at);
    Q_INVOKABLE void clear();
    Q_INVOKABLE void setRule(const QString &name, const QVariant &value);

    Q_INVOKABLE void pin(const QString &ref, bool on, const QVariantMap &words = {});
    Q_INVOKABLE void putOff(const QString &ref, double until, const QVariantMap &words = {});
    Q_INVOKABLE bool asksFirst(const QVariantMap &facts) const;
    Q_INVOKABLE QVariantList moments() const;
    // an entry is due (its `ring`): the popup that says so, once, whoever asks
    Q_INVOKABLE void ring(const QString &id, const QString &appName, const QString &icon, const QString &title, const QString &text);
    Q_INVOKABLE void silence(const QString &program, const QString &name, double until);
    Q_INVOKABLE void unsilence(const QString &program);
    Q_INVOKABLE bool isSilenced(const QString &program) const;
    Q_INVOKABLE void setCategory(const QString &program, const QString &event, const QString &category);
    // @p facts: {app, rc, event, appName, hint, group, private, site, isJob}, as an entry has them
    Q_INVOKABLE QString categoryOf(const QVariantMap &facts) const;
    Q_INVOKABLE QString programOf(const QString &app, const QString &rc, const QString &appName) const;
    Q_INVOKABLE QString codeIn(const QString &title, const QString &text) const;
    Q_INVOKABLE void copy(const QString &text, bool secret);
    Q_INVOKABLE bool matches(const QString &asked, const QString &text) const;

    // chat, file or system
    Q_INVOKABLE QString groupOf(const QString &desktopEntry, const QString &category, bool hasFiles) const;
    // what others write to him: a message, a mail, a web site, the phone
    Q_INVOKABLE bool isPrivate(const QString &desktopEntry, const QString &category, const QString &notifyRcName, const QString &origin, bool canReply, bool hasFiles) const;
    // what is known of it; it is looked at in a thread, as a disk of the network may not answer. filesChanged() when it is otherwise
    Q_INVOKABLE bool exists(const QUrl &url);
    Q_INVOKABLE bool isPicture(const QUrl &url) const;
    Q_INVOKABLE void showInFolder(const QUrl &url);
    // an icon of a single grey, that can take another colour
    Q_INVOKABLE bool isPlain(const QString &icon) const;
    // One of our own drawings (ng/*.svg, without the ending). As an address Qt would look for it in every folder of the icon theme first,
    // some milliseconds for each icon of the list
    Q_INVOKABLE QVariant sign(const QString &name) const;
    Q_INVOKABLE bool hasProgram(const QString &desktopEntry) const;
    Q_INVOKABLE void openProgram(const QString &desktopEntry);
    // a page of the settings: of Settings NG where it is, else @p other of KDE's
    Q_INVOKABLE void openPage(const QString &page, const QString &other);
    Q_INVOKABLE QString t(const QString &english, const QString &italian) const;
    // "16:41", "yesterday", "22 Dec"
    Q_INVOKABLE QString when(double milliseconds) const;
    // "16:41"
    Q_INVOKABLE QString clock(double milliseconds) const;
    // "Today", "Yesterday", "Monday 21 December"
    Q_INVOKABLE QString day(double milliseconds) const;
    // short: "today", "yesterday", "tomorrow", "Monday 28"
    Q_INVOKABLE QString shortDay(double milliseconds) const;
    // for a screen reader: "yesterday at 16:41"
    Q_INVOKABLE QString spoken(double milliseconds) const;
    Q_INVOKABLE QString bytes(double size) const;

Q_SIGNALS:
    void changed();
    void filesChanged();
    // what came of act(): "done", "cancelled", "failed: ..."
    void acted(const QString &id, const QString &result);
    void refused(const QString &ref, const QString &why);
    void returned(const QString &id);

private Q_SLOTS:
    void take(const QString &json);

private:
    void send(const QString &method, const QVariantList &arguments = {});
    void tellAgain();
    void dispatch(const QDBusMessage &message);
    void list();
    void sort();

    QVariantList m_entries;
    QVariantList m_silenced;
    QMap<QString, QString> m_corrections;
    // (asking for a desktop file is slow, and there are hundreds of entries)
    mutable QHash<QString, QStringList> m_kinds;
    // those being announced
    QSet<QString> m_ringing;
    QVariantMap m_rules;
    bool m_there = false;
    // what the service could not be told, for when it is back
    QList<QDBusMessage> m_untold;
    struct File {
        bool there = true;
        bool asking = false;
        qint64 asked = 0;
    };
    QHash<QString, File> m_files;
};

} // namespace NgNotify
