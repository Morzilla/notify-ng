/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "stocknotifications.h"

#include <QCoreApplication>
#include <QQmlEngine>
#include <QTimer>
#include <qqml.h>

#include <KConfigGroup>

#include <Plasma/Applet>
#include <Plasma/Containment>
#include <Plasma/Corona>
#include <PlasmaQuick/AppletQuickItem>

using namespace Qt::StringLiterals;

namespace NgNotify
{

static const QString s_stock = u"org.kde.plasma.notifications"_s;
static const char s_module[] = "plasma.applet.org.kde.plasma.notifications";

StockNotifications::StockNotifications(QObject *parent)
    : QObject(parent)
{
    connect(qApp, &QCoreApplication::aboutToQuit, this, [this] {
        m_ending = true;
    });
}

StockNotifications &StockNotifications::self()
{
    static auto *s_self = new StockNotifications(qApp);
    return *s_self;
}

StockNotifications *StockNotifications::create(QQmlEngine *engine, QJSEngine *)
{
    QQmlEngine::setObjectOwnership(&self(), QQmlEngine::CppOwnership);
    self().m_engine = engine;
    self().findGlobals();
    return &self();
}

QObject *StockNotifications::globals() const
{
    return m_globals;
}

static bool isTray(const Plasma::Containment *containment)
{
    const QString name = containment->pluginName();
    return name == "org.kde.plasma.systemtray"_L1 || name == "org.kde.plasma.private.systemtray"_L1;
}

void StockNotifications::hold(Plasma::Applet *ours)
{
    if (m_holders.contains(ours) || !ours->containment()) {
        return;
    }
    m_holders.insert(ours);
    m_corona = ours->containment()->corona();
    if (m_corona) {
        const auto containments = m_corona->containments();
        for (Plasma::Containment *containment : containments) {
            watch(containment);
        }
        connect(m_corona, &Plasma::Corona::containmentAdded, this, &StockNotifications::watch, Qt::UniqueConnection);
    } else {
        watch(ours->containment());
    }
    stop();
}

void StockNotifications::release(Plasma::Applet *ours)
{
    if (!m_holders.remove(ours) || !m_holders.isEmpty() || m_ending) {
        return;
    }
    // (later: at the end of the session there is no later, and nothing is to be started then)
    QTimer::singleShot(0, this, [this] {
        if (m_holders.isEmpty() && !m_ending) {
            start();
        }
    });
}

// A tray is a containment inside a panel
void StockNotifications::watch(Plasma::Containment *containment)
{
    m_watched.removeIf([](const QPointer<Plasma::Containment> &one) {
        return !one;
    });
    if (m_watched.contains(containment)) {
        return;
    }
    m_watched.append(containment);
    connect(containment, &Plasma::Containment::appletAdded, this, [this](Plasma::Applet *applet) {
        if (auto *inner = qobject_cast<Plasma::Containment *>(applet)) {
            watch(inner);
        }
        // (the tray is still at work with the applet it has just made)
        QTimer::singleShot(0, this, &StockNotifications::stop);
    });
    const auto applets = containment->applets();
    for (Plasma::Applet *applet : applets) {
        if (auto *inner = qobject_cast<Plasma::Containment *>(applet)) {
            watch(inner);
        }
    }
}

QList<Plasma::Containment *> StockNotifications::trays() const
{
    QList<Plasma::Containment *> list;
    for (const auto &one : m_watched) {
        if (one && isTray(one) && !one->destroyed()) {
            list.append(one);
        }
    }
    return list;
}

void StockNotifications::stop()
{
    if (m_holders.isEmpty() || m_ending) {
        return;
    }
    const auto all = trays();
    for (Plasma::Containment *tray : all) {
        const auto applets = tray->applets();
        for (Plasma::Applet *applet : applets) {
            if (applet->pluginName() != s_stock || applet->destroyed()) {
                continue;
            }
            m_seen = m_seen || PlasmaQuick::AppletQuickItem::hasItemForApplet(applet);
            if (!QMetaObject::invokeMethod(tray, "stopApplet", Qt::DirectConnection, Q_ARG(QString, s_stock))) {
                // (the same as it does)
                delete applet;
            }
            break;
        }
    }
    findGlobals();
}

void StockNotifications::start()
{
    const auto all = trays();
    for (Plasma::Containment *tray : all) {
        // (who had switched it off in the tray finds it as he left it)
        if (!tray->config().group(u"General"_s).readEntry("extraItems", QStringList()).contains(s_stock)) {
            continue;
        }
        if (!QMetaObject::invokeMethod(tray, "startApplet", Qt::DirectConnection, Q_ARG(QString, s_stock))) {
            tray->createApplet(s_stock, {u"org.kde.plasma:force-create"_s});
        }
    }
}

void StockNotifications::findGlobals()
{
    // Its QML has run too when it had been in a tray and was taken out before ours came: no tray tells of it then, and its
    // popups came beside ours, in the corner of the screen. But QML knows its module's types from the first use on. (254: the
    // version of a module that names none)
    m_seen = m_seen || qmlTypeId(s_module, 254, 0, "NotificationWindow") >= 0;
    // (asked for when it is not there, it would be made)
    if (m_globals || !m_seen || !m_engine) {
        return;
    }
    m_globals = m_engine->singletonInstance<QObject *>(s_module, "Globals");
    if (m_globals) {
        Q_EMIT globalsChanged();
    }
}

} // namespace NgNotify

#include "moc_stocknotifications.cpp"
