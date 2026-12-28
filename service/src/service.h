// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include "alarm.h"
#include "store.h"
#include "watchers.h"

#include <QDBusContext>
#include <QDBusVariant>
#include <QObject>
#include <QSet>
#include <QTimer>

/**
 * org.ng.Notify1 at /org/ng/Notify1: what was notified, and how it stands now.
 *
 *   List() -> s            {"entries": [...], "rules": {...}, "categories": {"program" or "program|event": category}, "silenced": [{program,
 *                          name, until}]} (see store.h for an entry), the latest first
 *   Refresh()              look again at what is followed (the list is being looked at)
 *   Record(s)              a notification arrived or was replaced: {key, app, rc, event, appName, icon, title, text, urls, group, created, silent,
 *                          failed, private, acts, hint, site, bell: the entry that this one says is back (see Ring)}
 *   Closed(s key)          the user closed it: it is not kept (one of several told as one entry: one less)
 *   Act(s id, s action) -> s   "raise": the limit of an entry, with the administrator's password. "done", "cancelled" or "failed: why"
 *   Dismiss(s id)          take an entry away; one still open is not told again until it went well once
 *   DismissAll(as ids)     the same for many at once
 *   Drop(s id, x at)       one capture of an entry that stands for several, by its moment (one that is not among its shots: one less)
 *   Clear()                everything but what is open
 *   SetRule(s name, v)     days, solvedHours, keepText, keepSilent, keepChosen
 *
 * What he does with an entry. It is given by its id, or by the key of a notification it stands for. The answer is "done", "gone" (no such
 * entry), "full" (as many as there can be) or "past" (that moment is over). @p words is {title, text, urls} of a private one, whose words are
 * not here: they are written only if keepChosen is "yes", and go when it is neither pinned nor put off nor back from that.
 *   Pin(s, b on, s words) -> s
 *   PutOff(s, x until, s words) -> s     0: not any more, it is where it was
 *   Ring(s) -> b           it is back, and whoever asks first is to say so: true only once
 * And of a program:
 *   Silence(s program, s name, x until)   no popups until then; 0: again
 *   SetCategory(s program, s event, s category)   where its notifications belong (of one event, or "" for all). "" for the category: as before
 *
 *   signal Changed(s)      what List() says, after a change
 */
class Service : public QObject, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.ng.Notify1")

public:
    explicit Service(QObject *parent = nullptr);

public Q_SLOTS:
    QString List();
    void Refresh();
    void Record(const QString &json);
    void Closed(const QString &key);
    QString Act(const QString &id, const QString &action);
    void Dismiss(const QString &id);
    void DismissAll(const QStringList &ids);
    void Drop(const QString &id, qlonglong at);
    void Clear();
    void SetRule(const QString &name, const QDBusVariant &value);
    QString Pin(const QString &which, bool on, const QString &words);
    QString PutOff(const QString &which, qlonglong until, const QString &words);
    bool Ring(const QString &which);
    void Silence(const QString &program, const QString &name, qlonglong until);
    void SetCategory(const QString &program, const QString &event, const QString &category);

Q_SIGNALS:
    void Changed(const QString &json);

private:
    void look();
    void lookAtBatteries();
    void settle(const Reading &reading, qint64 now);
    void settleGone(const QString &watch, const QSet<QString> &there, qint64 now);
    void hush(const QString &id, qint64 now);
    void record(const QJsonObject &said);
    QJsonObject *find(const QString &which);
    void keepWords(QJsonObject &entry, const QString &words);
    void letGo(QJsonObject &entry);
    void moments();
    void changed(bool save = true);
    void rest();
    QString told() const;

    Store m_store;
    Rules m_rules;
    Programs m_programs;
    Alarm m_alarm;
    QTimer m_poll;
    QTimer m_idle;
    QTimer m_tell;
    int m_acting = 0;
    bool m_asking = false;
    // told while the batteries are being asked, which it may be about
    QList<QJsonObject> m_waiting;
};
