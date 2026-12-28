/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The glass of the window, the same as Breeze NG's windows: the sheet, the washes, three soft lights in the corners and the
// grain (Helper::renderAuroraLightsNow in its breezehelper.cpp, painted by the same code, see auroralights.h), and on it the
// glass of a side column (that of Dolphin NG's places panel), if there is one: the class is Menu NG's.

#pragma once

#include <QColor>
#include <QImage>
#include <QQuickItem>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

class GlassLight : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    /** The sheet, with its cover. */
    Q_PROPERTY(QColor sheet MEMBER m_sheet NOTIFY changed)
    /** Laid over the whole sheet, the first at the bottom; nothing on a dark scheme. */
    Q_PROPERTY(QColor frost MEMBER m_frost NOTIFY changed)
    Q_PROPERTY(QColor tint MEMBER m_tint NOTIFY changed)
    /** The lights: the first at the top left and at the bottom right, the second at the top right; `mirrored`: the other way
        round. How strong they are is apart, it can be more than a whole. */
    Q_PROPERTY(QColor first MEMBER m_first NOTIFY changed)
    Q_PROPERTY(QColor second MEMBER m_second NOTIFY changed)
    Q_PROPERTY(qreal firstPower MEMBER m_firstPower NOTIFY changed)
    Q_PROPERTY(qreal secondPower MEMBER m_secondPower NOTIFY changed)
    Q_PROPERTY(bool mirrored MEMBER m_mirrored NOTIFY changed)
    Q_PROPERTY(int grain MEMBER m_grain NOTIFY changed)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    /** The light along the edge (AuroraThickness, 0: none), and what it takes its colours from. */
    Q_PROPERTY(int thickness MEMBER m_thickness NOTIFY changed)
    Q_PROPERTY(QColor accent MEMBER m_accent NOTIFY changed)
    Q_PROPERTY(QColor secondAccent MEMBER m_secondAccent NOTIFY changed)
    Q_PROPERTY(bool dark MEMBER m_dark NOTIFY changed)
    /** The side column (none: an empty one): the cover its sheet has there, the veil over it, its edge. */
    Q_PROPERTY(QRectF side MEMBER m_side NOTIFY changed)
    Q_PROPERTY(qreal sideRadius MEMBER m_sideRadius NOTIFY changed)
    Q_PROPERTY(qreal sideCover MEMBER m_sideCover NOTIFY changed)
    Q_PROPERTY(QColor sideTop MEMBER m_sideTop NOTIFY changed)
    Q_PROPERTY(QColor sideFoot MEMBER m_sideFoot NOTIFY changed)
    Q_PROPERTY(QColor sideEdge MEMBER m_sideEdge NOTIFY changed)
    /** The column in relief (PanelLook): 0 flat, 1 raised, 2 with the second colour towards the foot. */
    Q_PROPERTY(int relief MEMBER m_relief NOTIFY changed)
    Q_PROPERTY(QColor reliefTint MEMBER m_reliefTint NOTIFY changed)

public:
    explicit GlassLight(QQuickItem *parent = nullptr);

    /** The glass as a picture, `size` in points. */
    QImage drawn(QSizeF size, qreal dpr) const;

Q_SIGNALS:
    void changed();

protected:
    void updatePolish() override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;

private:
    void paintSide(QPainter *painter) const;

    QImage m_image;
    QColor m_sheet = Qt::transparent;
    QColor m_frost = Qt::transparent;
    QColor m_tint = Qt::transparent;
    QColor m_first = Qt::transparent;
    QColor m_second = Qt::transparent;
    QColor m_accent = Qt::transparent;
    QColor m_secondAccent;
    QColor m_sideTop = Qt::transparent;
    QColor m_sideFoot = Qt::transparent;
    QColor m_sideEdge = Qt::transparent;
    QColor m_reliefTint = Qt::transparent;
    QRectF m_side;
    qreal m_firstPower = 0;
    qreal m_secondPower = 0;
    qreal m_radius = 0;
    qreal m_sideRadius = 0;
    qreal m_sideCover = 0;
    int m_grain = 0;
    int m_thickness = 0;
    int m_relief = 0;
    bool m_mirrored = false;
    bool m_dark = true;
    bool m_new = false;
};

} // namespace NgNotify
