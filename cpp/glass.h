/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The light in the glass of the menu: a ground and three soft lights, as one picture. The lights are placed, and fade, as
// those of Breeze NG's windows (renderAuroraLightsNow in its breezehelper.cpp). They are faint and wide, a
// few steps of 1/255 over hundreds of points: drawn as plain gradients one on the other they show as rings. Here they are
// mixed first, exactly, and a grain finer than one step is added before the numbers are rounded.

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
    /** The ground goes from the first colour on the left to the second on the right. */
    Q_PROPERTY(QColor ground MEMBER m_ground NOTIFY changed)
    Q_PROPERTY(QColor groundEnd MEMBER m_groundEnd NOTIFY changed)
    /** At the top left, at the top right, at the bottom right; `mirrored`: the other way round. */
    Q_PROPERTY(QColor sky MEMBER m_sky NOTIFY changed)
    Q_PROPERTY(QColor glow MEMBER m_glow NOTIFY changed)
    Q_PROPERTY(QColor dusk MEMBER m_dusk NOTIFY changed)
    Q_PROPERTY(bool mirrored MEMBER m_mirrored NOTIFY changed)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    /** How many points of the page are one of the drawing the lights were measured on. */
    Q_PROPERTY(qreal zoom MEMBER m_zoom NOTIFY changed)

public:
    explicit GlassLight(QQuickItem *parent = nullptr);

    struct Light {
        QColor colour;
        QPointF at;
        QSizeF size;
    };
    /** `lights`: the first lies over the others. All in points of the image. Without `groundEnd` the ground is one colour. */
    static QImage drawn(QSize size, const QColor &ground, const QList<Light> &lights, qreal radius, const QColor &groundEnd = {});

Q_SIGNALS:
    void changed();

protected:
    void updatePolish() override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;

private:
    QImage m_image;
    QColor m_ground;
    QColor m_groundEnd;
    QColor m_sky;
    QColor m_glow;
    QColor m_dusk;
    bool m_mirrored = false;
    qreal m_radius = 0;
    qreal m_zoom = 1;
    bool m_new = false;
};

} // namespace NgNotify
