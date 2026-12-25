/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <QPointer>
#include <QSet>
#include <qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

namespace Plasma
{
class Applet;
class Containment;
class Corona;
}

namespace NgNotify
{

// Plasma's own notifications applet, which lives in the system tray, and ours: only one of them shows what arrives.
//
// The D-Bus side needs no choice. In one plasmashell there is one server (NotificationManager::Server, in Plasma's
// library), which owns org.freedesktop.Notifications, and one list of the notifications: the applets only show them. What
// would be there twice are the popups and the bells. So, as long as an applet of ours is there, Plasma's is stopped in every
// tray, with the tray's own means (those it uses for the applets that come and go with a D-Bus service).
//
// Nothing of it is written: in the tray's settings Plasma's applet stays enabled. When ours is taken away it is started
// again at once; when ours is uninstalled, or cannot be loaded, it is there from the next start of Plasma by itself.
//
// One thing stays of an applet whose QML has already run: its singleton "Globals", which makes the popups and lives as long
// as the shell. `globals` is that object, for our own Globals.qml to keep it quiet.
class StockNotifications : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QObject *globals READ globals NOTIFY globalsChanged)

public:
    static StockNotifications &self();
    static StockNotifications *create(QQmlEngine *engine, QJSEngine *);

    void hold(Plasma::Applet *ours);
    void release(Plasma::Applet *ours);
    QObject *globals() const;

Q_SIGNALS:
    void globalsChanged();

private:
    explicit StockNotifications(QObject *parent);
    void watch(Plasma::Containment *containment);
    void stop();
    void start();
    void findGlobals();
    QList<Plasma::Containment *> trays() const;

    QSet<const QObject *> m_holders;
    QList<QPointer<Plasma::Containment>> m_watched;
    QPointer<Plasma::Corona> m_corona;
    QPointer<QQmlEngine> m_engine;
    QPointer<QObject> m_globals;
    // its QML has run in this shell
    bool m_seen = false;
    bool m_ending = false;
};

} // namespace NgNotify
