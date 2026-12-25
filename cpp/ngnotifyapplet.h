/*
    SPDX-FileCopyrightText: 2018 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#pragma once

#include <QQuickItem>
#include <QWindow>

#include <Plasma/Applet>

namespace NgNotify
{

class InputDisabler : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    Q_INVOKABLE void makeTransparentForInput(QQuickItem *item);
};

// Plasma's own notifications applet, and what it does not need: it keeps Plasma's one out of the tray while it is there
// (see StockNotifications).
class NgNotifyApplet : public Plasma::Applet
{
    Q_OBJECT

    Q_PROPERTY(QWindow *focussedPlasmaDialog READ focussedPlasmaDialog NOTIFY focussedPlasmaDialogChanged)
    Q_PROPERTY(QQuickItem *systemTrayRepresentation READ systemTrayRepresentation CONSTANT)
    /** The user has taken it away (it can be brought back for a minute, and then it is false again). */
    Q_PROPERTY(bool gone READ gone NOTIFY goneChanged)

public:
    explicit NgNotifyApplet(QObject *parent, const KPluginMetaData &data, const QVariantList &args);
    ~NgNotifyApplet() override;

    void init() override;

    QWindow *focussedPlasmaDialog() const;
    QQuickItem *systemTrayRepresentation() const;
    bool gone() const;

    Q_INVOKABLE void forceActivateWindow(QWindow *window);

Q_SIGNALS:
    void focussedPlasmaDialogChanged();
    void goneChanged();
    /** Another panel was made. */
    void panelAdded();

private:
    void look();

    bool m_gone = false;
};

} // namespace NgNotify
