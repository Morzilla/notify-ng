/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What Breeze NG's own settings say of its colours, and a colour scheme does not: the second colour, on which side the
// lights are, and whether selections are full. Without Breeze NG they are at their defaults: no colour of its own, the
// accent on the left, not full.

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
    /** the hue of the second colour, or -1: the one next to the accent */
    Q_PROPERTY(qreal secondHue READ secondHue NOTIFY changed)
    Q_PROPERTY(bool full READ full NOTIFY changed)
    /** the accent's light at the top right and the second one at the top left, not the other way round */
    Q_PROPERTY(bool accentRight READ accentRight NOTIFY changed)

public:
    explicit ThemeAccent(QObject *parent = nullptr);

    qreal secondHue() const;
    bool full() const;
    bool accentRight() const;

Q_SIGNALS:
    void changed();

private:
    void read();

    QTimer m_later;
    qreal m_secondHue = -1;
    bool m_full = false;
    bool m_accentRight = false;
};
}
