/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What Breeze NG's settings say of its glass, as its windows read them (breezengrc; the names and the defaults are those of
// kstyle/breeze.kcfg there), followed while they change. What is made of them is in Look.qml. Without Breeze NG they are at
// their defaults.

#pragma once

#include <QColor>
#include <QObject>
#include <QTimer>
#include <qqmlintegration.h>

// (the same class as Menu NG's; both can be in one process)
namespace NgNotify
{
class ThemeAccent : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    /** the second colour; none (transparent): the hue next to the accent's */
    Q_PROPERTY(QColor second MEMBER m_second NOTIFY changed)
    /** the accent's light at the top right and the second one at the top left, not the other way round */
    Q_PROPERTY(bool accentRight MEMBER m_accentRight NOTIFY changed)
    /** selections in the full accent, with white letters */
    Q_PROPERTY(bool full MEMBER m_full NOTIFY changed)
    /** the airier glass, "Breeze NG Aurora Light" */
    Q_PROPERTY(bool airy MEMBER m_airy NOTIFY changed)
    /** a tinge of the accent in the light surfaces */
    Q_PROPERTY(bool tinted MEMBER m_tinted NOTIFY changed)
    /** per cent; -1: the preset of the scheme */
    Q_PROPERTY(int body MEMBER m_body NOTIFY changed)
    Q_PROPERTY(int side MEMBER m_side NOTIFY changed)
    /** per cent */
    Q_PROPERTY(int menu MEMBER m_menu NOTIFY changed)
    Q_PROPERTY(int menuAccent MEMBER m_menuAccent NOTIFY changed)
    Q_PROPERTY(int panelVeil MEMBER m_panelVeil NOTIFY changed)
    Q_PROPERTY(int buttonVeil MEMBER m_buttonVeil NOTIFY changed)
    Q_PROPERTY(int grain MEMBER m_grain NOTIFY changed)
    Q_PROPERTY(int thickness MEMBER m_thickness NOTIFY changed)
    /** of all the lights, 1 as they are made; and of each colour's (0 without the lights in the corners) */
    Q_PROPERTY(qreal lights MEMBER m_lights NOTIFY changed)
    Q_PROPERTY(qreal firstLight MEMBER m_firstLight NOTIFY changed)
    Q_PROPERTY(qreal secondLight MEMBER m_secondLight NOTIFY changed)
    /** the sidebars up to the edges of the window, and their relief: 0 flat, 1 raised, 2 tinted */
    Q_PROPERTY(bool flush MEMBER m_flush NOTIFY changed)
    Q_PROPERTY(int relief MEMBER m_relief NOTIFY changed)
    /** round light letters: 0 never, 1 where they may be hard to read, 2 always */
    Q_PROPERTY(int halo MEMBER m_halo NOTIFY changed)

public:
    explicit ThemeAccent(QObject *parent = nullptr);

Q_SIGNALS:
    void changed();

private:
    void read();

    QTimer m_later;
    QColor m_second = Qt::transparent;
    bool m_accentRight = false;
    bool m_full = false;
    bool m_airy = false;
    bool m_tinted = true;
    bool m_flush = false;
    int m_body = -1;
    int m_side = -1;
    int m_menu = 75;
    int m_menuAccent = 20;
    int m_panelVeil = 5;
    int m_buttonVeil = 7;
    int m_grain = 30;
    int m_thickness = 0;
    int m_relief = 0;
    int m_halo = 1;
    qreal m_lights = 1;
    qreal m_firstLight = 1;
    qreal m_secondLight = 1;
};
}
