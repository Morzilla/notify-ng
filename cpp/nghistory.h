/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#pragma once

#include <QObject>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>
#include <qqmlregistration.h>

// NG: the panel's side of the history kept by ng-notifyd (org.ng.Notify1): what arrives is told to it, what it knows is
// here as `entries`. Nothing waits for it: without the service the list shows what Plasma itself has, as before.
class NgHistory : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList entries READ entries NOTIFY changed)
    Q_PROPERTY(QVariantMap rules READ rules NOTIFY changed)
    // the service has answered at least once
    Q_PROPERTY(bool there READ there NOTIFY changed)
    // this run of the shell: the numbers of the notifications begin again with every run
    Q_PROPERTY(QString session READ session CONSTANT)

public:
    explicit NgHistory(QObject *parent = nullptr);

    QVariantList entries() const;
    QVariantMap rules() const;
    bool there() const;
    QString session() const;

    Q_INVOKABLE void record(const QVariantMap &notification);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void act(const QString &id, const QString &action);
    Q_INVOKABLE void dismiss(const QString &id);
    Q_INVOKABLE void clear();
    Q_INVOKABLE void setRule(const QString &name, const QVariant &value);

    // chat, file or system
    Q_INVOKABLE QString groupOf(const QString &desktopEntry, const QString &category, bool hasFiles) const;
    Q_INVOKABLE bool exists(const QUrl &url) const;
    Q_INVOKABLE bool isPicture(const QUrl &url) const;
    Q_INVOKABLE void showInFolder(const QUrl &url);
    Q_INVOKABLE bool hasProgram(const QString &desktopEntry) const;
    Q_INVOKABLE void openProgram(const QString &desktopEntry);
    // a page of the settings: of Settings NG where it is, else @p other of KDE's
    Q_INVOKABLE void openPage(const QString &page, const QString &other);
    Q_INVOKABLE QString t(const QString &english, const QString &italian) const;
    // "16:41", "yesterday", "22 Dec"
    Q_INVOKABLE QString when(double milliseconds) const;
    Q_INVOKABLE QString bytes(double size) const;

Q_SIGNALS:
    void changed();
    // what came of act(): "done", "cancelled", "failed: ..."
    void acted(const QString &id, const QString &result);

private Q_SLOTS:
    void take(const QString &json);

private:
    void send(const QString &method, const QVariantList &arguments = {});

    QVariantList m_entries;
    QVariantMap m_rules;
    bool m_there = false;
};
