/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "glass.h"

#include "auroralights.h"

#include <QPainterPath>
#include <QQuickWindow>
#include <QSGImageNode>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

// The lights are those of the windows (places, colours, strengths); only their reach is a little longer, for a softer shade
static constexpr qreal s_reach = 1.1;

GlassLight::GlassLight(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
    connect(this, &GlassLight::changed, this, &QQuickItem::polish);
}

void GlassLight::geometryChange(const QRectF &now, const QRectF &before)
{
    QQuickItem::geometryChange(now, before);
    if (now.size() != before.size()) {
        polish();
    }
    update();
}

void GlassLight::itemChange(ItemChange change, const ItemChangeData &data)
{
    QQuickItem::itemChange(change, data);
    if (change == ItemDevicePixelRatioHasChanged || change == ItemSceneChange) {
        polish();
    }
}

void GlassLight::updatePolish()
{
    if (!window() || width() < 1 || height() < 1) {
        return;
    }
    m_image = drawn(size(), window()->effectiveDevicePixelRatio());
    m_new = true;
    update();
}

QImage GlassLight::drawn(QSizeF size, qreal dpr) const
{
    QImage image((size * dpr).toSize().expandedTo(QSize(1, 1)), QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    image.setDevicePixelRatio(dpr);
    const QRectF rect(QPointF(0, 0), size);
    QPainter painter(&image);
    painter.fillRect(rect, m_sheet);

    QList<QColor> washes;
    for (const QColor &wash : {m_frost, m_tint}) {
        if (wash.alpha() > 0) {
            washes.append(wash);
        }
    }
    const qreal reach = s_reach * std::clamp(rect.width() * 0.55, 260.0, 620.0);
    const QList<NgGlass::AuroraLight> lights{
        {m_mirrored ? rect.topRight() : rect.topLeft(), reach, m_first, 0.52 * m_firstPower},
        {m_mirrored ? rect.topLeft() : rect.topRight(), reach * 0.8, m_second, 0.36 * m_secondPower},
        {m_mirrored ? rect.bottomLeft() : rect.bottomRight(), reach * 0.9, m_first, 0.32 * m_firstPower},
    };
    NgGlass::paintAuroraLights(&painter, rect, m_sheet, washes, lights, m_grain);
    painter.setRenderHint(QPainter::Antialiasing);
    if (!m_side.isEmpty()) {
        painter.save();
        paintSide(&painter);
        painter.restore();
    }
    NgGlass::paintAuroraThickness(&painter, rect, Qt::LeftEdge | Qt::RightEdge | Qt::BottomEdge | Qt::TopEdge, 0, m_thickness, m_dark, 1, m_accent, m_secondAccent, m_radius);

    if (m_radius > 0) {
        // the corners are cut away
        QPainterPath outside;
        outside.addRect(rect.adjusted(-1, -1, 1, 1));
        outside.addRoundedRect(rect, m_radius, m_radius);
        painter.setCompositionMode(QPainter::CompositionMode_DestinationOut);
        painter.fillPath(outside, Qt::black);
    }
    return image;
}

// As DolphinDockWidget::paintNgGlass of Dolphin NG and Helper::renderPanelRelief of Breeze NG
void GlassLight::paintSide(QPainter *painter) const
{
    painter->setClipRect(m_side);
    painter->setPen(Qt::NoPen);
    const auto fill = [&](const QBrush &brush) {
        painter->setBrush(brush);
        painter->drawRoundedRect(m_side, m_sideRadius, m_sideRadius);
    };
    const qreal cover = m_sheet.alphaF();
    if (m_sideCover < cover - 0.005) {
        painter->setCompositionMode(QPainter::CompositionMode_DestinationOut);
        fill(QColor::fromRgbF(0, 0, 0, float(1 - m_sideCover / cover)));
        painter->setCompositionMode(QPainter::CompositionMode_SourceOver);
    } else if (m_sideCover > cover + 0.005) {
        QColor thicker = m_sheet;
        thicker.setAlphaF(float((m_sideCover - cover) / (1 - cover)));
        fill(thicker);
    }
    const auto down = [this](const QColor &top, const QColor &foot) {
        QLinearGradient gradient(m_side.topLeft(), m_side.bottomLeft());
        gradient.setColorAt(0, top);
        gradient.setColorAt(1, foot);
        return gradient;
    };
    fill(down(m_sideTop, m_sideFoot));
    const auto line = [&](const QColor &colour) {
        painter->setBrush(Qt::NoBrush);
        painter->setPen(QPen(colour, 1));
        painter->drawRoundedRect(m_side.adjusted(0.5, 0.5, -0.5, -0.5), std::max(0.0, m_sideRadius - 0.5), std::max(0.0, m_sideRadius - 0.5));
        painter->setPen(Qt::NoPen);
    };
    if (m_sideEdge.alpha() > 0) {
        line(m_sideEdge);
    }
    if (m_relief > 0) {
        const auto white = [](qreal alpha) {
            return QColor::fromRgbF(1, 1, 1, float(alpha));
        };
        const bool tinted = m_relief == 2;
        QLinearGradient light = down(white(m_dark ? 0.065 : 0.5), tinted ? m_reliefTint : white(m_dark ? 0.035 : 0.3));
        if (tinted) {
            light.setColorAt(0.35, white(m_dark ? 0.05 : 0.42));
        }
        fill(light);
        line(m_dark ? QColor(255, 255, 255, 20) : QColor(0, 0, 0, 18));
        // the faint light along its upper edge
        QColor bright = QColor(255, 255, 255, m_dark ? 18 : 190);
        QLinearGradient top(m_side.topLeft(), m_side.topRight());
        top.setColorAt(0.2, bright);
        top.setColorAt(0.8, bright);
        bright.setAlpha(0);
        top.setColorAt(0, bright);
        top.setColorAt(1, bright);
        painter->setPen(QPen(QBrush(top), 1));
        painter->drawLine(QPointF(m_side.left() + m_sideRadius, m_side.top() + 1.5), QPointF(m_side.right() - m_sideRadius, m_side.top() + 1.5));
    }
}

QSGNode *GlassLight::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    if (m_image.isNull()) {
        delete old;
        return nullptr;
    }
    auto *node = static_cast<QSGImageNode *>(old);
    const bool first = !node;
    if (first) {
        node = window()->createImageNode();
        node->setOwnsTexture(true);
        node->setFiltering(QSGTexture::Nearest);
    }
    if (first || m_new) {
        node->setTexture(window()->createTextureFromImage(m_image));
        node->setSourceRect(QRectF(QPointF(0, 0), QSizeF(m_image.size())));
        m_new = false;
    }
    // (one point of the picture is one of the screen: stretched, the grain would show)
    const qreal dpr = window()->effectiveDevicePixelRatio();
    node->setRect(QRectF(QPointF(0, 0), QSizeF(m_image.size()) / dpr));
    return node;
}

} // namespace NgNotify

#include "moc_glass.cpp"
