/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "glass.h"

#include <QQuickWindow>
#include <QSGImageNode>

#include <array>
#include <cmath>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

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
    const qreal dpr = window()->effectiveDevicePixelRatio();
    const qreal unit = m_zoom * dpr;
    const QSize size(int(std::ceil(width() * dpr)), int(std::ceil(height() * dpr)));
    const qreal reach = std::clamp(0.55 * size.width(), 260 * unit, 620 * unit);
    const qreal here = m_mirrored ? size.width() : 0;
    const qreal there = size.width() - here;
    const QList<Light> lights{
        {m_sky, QPointF(here, 0), QSizeF(reach, reach)},
        {m_glow, QPointF(there, 0), QSizeF(reach, reach) * 0.8},
        {m_dusk, QPointF(there, size.height()), QSizeF(reach, reach) * 0.9},
    };
    // (the ground turns with the lights: against it, the two colours would put each other out)
    const bool turned = m_mirrored && m_groundEnd.isValid();
    m_image = drawn(size, turned ? m_groundEnd : m_ground, lights, m_radius * dpr, turned ? m_ground : m_groundEnd);
    m_new = true;
    update();
}

QImage GlassLight::drawn(QSize size, const QColor &ground, const QList<Light> &lights, qreal radius, const QColor &groundEnd)
{
    QImage image(size, QImage::Format_ARGB32_Premultiplied);
    struct Lamp {
        std::array<float, 4> c;
        float x, y, w, h;
    };
    const auto numbers = [](const QColor &c) {
        return std::array<float, 4>{c.redF(), c.greenF(), c.blueF(), c.alphaF()};
    };
    QList<Lamp> lamps;
    for (const Light &light : lights) {
        lamps.append({numbers(light.colour), float(light.at.x()), float(light.at.y()), float(1 / light.size.width()), float(1 / light.size.height())});
    }
    const int w = size.width();
    const int h = size.height();
    // (every line has the same ground, its colours multiplied by their cover)
    std::vector<std::array<float, 4>> plain(w);
    {
        const std::array<float, 4> from = numbers(ground);
        const std::array<float, 4> to = groundEnd.isValid() ? numbers(groundEnd) : from;
        for (int x = 0; x < w; ++x) {
            const float part = (float(x) + 0.5F) / float(w);
            const float cover = from[3] + (to[3] - from[3]) * part;
            for (int i = 0; i < 3; ++i) {
                plain[x][i] = (from[i] + (to[i] - from[i]) * part) * cover;
            }
            plain[x][3] = cover;
        }
    }
    std::vector<std::array<float, 4>> line(w);
    quint32 seed = 0x9e3779b9;
    const auto r = float(std::min<qreal>(radius, std::min(w, h) / 2.0));
    for (int y = 0; y < h; ++y) {
        line = plain;
        for (auto lamp = lamps.crbegin(); lamp != lamps.crend(); ++lamp) {
            const float dy = (float(y) + 0.5F - lamp->y) * lamp->h;
            if (std::abs(dy) >= 1) {
                continue;
            }
            const float reach = std::sqrt(1 - dy * dy) / lamp->w;
            const int from = std::max(0, int(lamp->x - reach));
            const int to = std::min(w, int(lamp->x + reach) + 1);
            for (int x = from; x < to; ++x) {
                const float dx = (float(x) + 0.5F - lamp->x) * lamp->w;
                const float d = std::sqrt(dx * dx + dy * dy);
                // (46 % of it is left at 45 % of the way, nothing at the end)
                const float a = (d < 0.45F ? 1 - 1.2F * d : std::max(0.0F, 0.46F * (1 - d) / 0.55F)) * lamp->c[3];
                std::array<float, 4> &p = line[x];
                p[0] = lamp->c[0] * a + p[0] * (1 - a);
                p[1] = lamp->c[1] * a + p[1] * (1 - a);
                p[2] = lamp->c[2] * a + p[2] * (1 - a);
                p[3] = a + p[3] * (1 - a);
            }
        }
        auto *out = reinterpret_cast<QRgb *>(image.scanLine(y));
        const bool rounded = float(y) < r || float(y) >= float(h) - r;
        for (int x = 0; x < w; ++x) {
            seed ^= seed << 13;
            seed ^= seed >> 17;
            seed ^= seed << 5;
            // (the same grain in the three colours: a grey one, that nobody sees)
            const float grain = float(seed & 0xffff) / 65536.0F;
            const std::array<float, 4> &p = line[x];
            float cover = 1;
            if (rounded && (float(x) < r || float(x) >= float(w) - r)) {
                const float cx = std::max({r - float(x) - 0.5F, float(x) + 0.5F - float(w) + r, 0.0F});
                const float cy = std::max({r - float(y) - 0.5F, float(y) + 0.5F - float(h) + r, 0.0F});
                cover = std::clamp(r + 0.5F - std::sqrt(cx * cx + cy * cy), 0.0F, 1.0F);
            }
            const int a = std::min(255, int(p[3] * cover * 255 + 0.5F));
            const auto step = [&](float c) {
                return std::min(a, int(c * cover * 255 + grain));
            };
            out[x] = qRgba(step(p[0]), step(p[1]), step(p[2]), a);
        }
    }
    return image;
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
