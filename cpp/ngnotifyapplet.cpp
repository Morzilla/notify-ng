/*
    SPDX-FileCopyrightText: 2018 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "ngnotifyapplet.h"
#include "stocknotifications.h"

#include <QGuiApplication>

#include <KPluginFactory>
#include <KX11Extras>

#include <Plasma/Containment>
#include <Plasma/Corona>
#include <PlasmaQuick/AppletQuickItem>
#include <PlasmaQuick/Dialog>
#include <PlasmaQuick/PlasmaWindow>

namespace NgNotify
{

void InputDisabler::makeTransparentForInput(QQuickItem *item)
{
    if (item) {
        item->setAcceptedMouseButtons(Qt::NoButton);
        item->setAcceptHoverEvents(false);
        item->setAcceptTouchEvents(false);
        item->unsetCursor();
    }
}

NgNotifyApplet::NgNotifyApplet(QObject *parent, const KPluginMetaData &data, const QVariantList &args)
    : Plasma::Applet(parent, data, args)
{
    connect(qApp, &QGuiApplication::focusWindowChanged, this, &NgNotifyApplet::focussedPlasmaDialogChanged);
    connect(this, &Plasma::Applet::destroyedChanged, this, &NgNotifyApplet::look);
}

NgNotifyApplet::~NgNotifyApplet()
{
    StockNotifications::self().release(this);
}

void NgNotifyApplet::init()
{
    if (containment()) {
        // (with its panel goes the applet)
        connect(containment(), &Plasma::Applet::destroyedChanged, this, &NgNotifyApplet::look);
        if (auto *corona = containment()->corona()) {
            connect(corona, &Plasma::Corona::containmentAdded, this, &NgNotifyApplet::panelAdded);
        }
    }
    look();
}

void NgNotifyApplet::look()
{
    const bool gone = destroyed() || (containment() && containment()->destroyed());
    if (gone) {
        StockNotifications::self().release(this);
    } else {
        StockNotifications::self().hold(this);
    }
    if (gone != m_gone) {
        m_gone = gone;
        Q_EMIT goneChanged();
    }
}

bool NgNotifyApplet::gone() const
{
    return m_gone;
}

static bool isPlasmaWindow(QWindow *window)
{
    return qobject_cast<PlasmaQuick::Dialog *>(window) || qobject_cast<PlasmaQuick::PlasmaWindow *>(window);
}

QWindow *NgNotifyApplet::focussedPlasmaDialog() const
{
    auto *focusWindow = qApp->focusWindow();
    if (isPlasmaWindow(focusWindow)) {
        return focusWindow;
    }
    if (focusWindow && isPlasmaWindow(focusWindow->transientParent())) {
        return focusWindow->transientParent();
    }
    return nullptr;
}

QQuickItem *NgNotifyApplet::systemTrayRepresentation() const
{
    auto *c = containment();
    if (!c || strcmp(c->metaObject()->className(), "SystemTray") != 0) {
        return nullptr;
    }
    return PlasmaQuick::AppletQuickItem::itemForApplet(c);
}

void NgNotifyApplet::forceActivateWindow(QWindow *window)
{
    if (window && window->winId()) {
        KX11Extras::forceActiveWindow(window->winId());
    }
}

} // namespace NgNotify

using NgNotify::NgNotifyApplet;
K_PLUGIN_CLASS_WITH_JSON(NgNotifyApplet, "metadata.json")

#include "ngnotifyapplet.moc"

#include "moc_ngnotifyapplet.cpp"
