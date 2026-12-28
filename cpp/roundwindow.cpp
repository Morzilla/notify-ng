/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "roundwindow.h"

#include <PlasmaQuick/PlasmaWindow>

#include <KWindowEffects>
#include <KWindowShadow>
#include <KWindowSystem>

#include <QGuiApplication>
#include <QImage>

#include <algorithm>
#include <cmath>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

RoundWindow::RoundWindow(QQuickItem *parent)
    : QQuickItem(parent)
{
    connect(this, &RoundWindow::wanted, this, &RoundWindow::shape);
    connect(this, &RoundWindow::wanted, this, &RoundWindow::castShadow);
    // (after Plasma has made its own shadow again)
    connect(&m_theme, &Plasma::Theme::themeChanged, this, &RoundWindow::shape, Qt::QueuedConnection);
    connect(&m_theme, &Plasma::Theme::themeChanged, this, &RoundWindow::castShadow, Qt::QueuedConnection);
}

RoundWindow::~RoundWindow()
{
    release();
}

bool RoundWindow::active() const
{
    return m_window && m_ground;
}

bool RoundWindow::blurred() const
{
    return m_blurred;
}

QRectF RoundWindow::outline() const
{
    return m_outline;
}

void RoundWindow::itemChange(ItemChange change, const ItemChangeData &data)
{
    QQuickItem::itemChange(change, data);
    if (change == ItemSceneChange) {
        release();
        take(data.window);
    }
}

void RoundWindow::take(QQuickWindow *window)
{
    auto *popup = qobject_cast<PlasmaQuick::PlasmaWindow *>(window);
    if (!popup || !KWindowSystem::isPlatformWayland()) {
        return;
    }
    const QList<QQuickItem *> items = popup->contentItem()->childItems();
    const auto ground = std::ranges::find_if(items, [](const QQuickItem *item) {
        return QByteArrayView(item->metaObject()->className()).endsWith("DialogBackground") && item->metaObject()->indexOfSignal("maskChanged()") >= 0;
    });
    if (ground == items.end()) {
        return;
    }
    m_window = popup;
    m_ground = *ground;
    m_ground->setOpacity(0);
    // Plasma answers to these first, with the shape of its style, and we after it
    connect(m_ground, SIGNAL(maskChanged()), this, SLOT(shape()));
    connect(popup, &PlasmaQuick::PlasmaWindow::bordersChanged, this, &RoundWindow::shape);
    connect(popup, &PlasmaQuick::PlasmaWindow::bordersChanged, this, &RoundWindow::castShadow);
    connect(popup, &QWindow::widthChanged, this, &RoundWindow::shape);
    connect(popup, &QWindow::heightChanged, this, &RoundWindow::shape);
    connect(popup, &QWindow::visibleChanged, this, &RoundWindow::castShadow);
    shape();
    castShadow();
    Q_EMIT activeChanged();
}

void RoundWindow::release()
{
    if (!m_window && !m_ground) {
        return;
    }
    m_shadow.reset();
    if (m_ground) {
        disconnect(m_ground, nullptr, this, nullptr);
        m_ground->setOpacity(1);
    }
    if (m_window) {
        disconnect(m_window, nullptr, this, nullptr);
    }
    m_window = nullptr;
    m_ground = nullptr;
    Q_EMIT activeChanged();
}

void RoundWindow::shape()
{
    if (!active() || m_radius <= 0 || m_window->size().isEmpty()) {
        return;
    }
    const QRectF outline = outlineOf(m_window->size(), m_window->borders(), m_radius);
    if (outline != m_outline) {
        m_outline = outline;
        Q_EMIT outlineChanged();
    }
    const bool blurred = m_theme.blurBehindEnabled() && KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
    if (blurred != m_blurred) {
        m_blurred = blurred;
        Q_EMIT blurredChanged();
    }
    const QRegion region = regionOf(outline, m_radius, m_window->size());
    KWindowEffects::enableBlurBehind(m_window, m_theme.blurBehindEnabled(), region);
    KWindowEffects::enableBackgroundContrast(m_window,
                                             m_theme.backgroundContrastEnabled(),
                                             m_theme.backgroundContrast(),
                                             m_theme.backgroundIntensity(),
                                             m_theme.backgroundSaturation(),
                                             region);
    m_window->setMask(region);
}

void RoundWindow::castShadow()
{
    if (!active() || m_radius <= 0) {
        return;
    }
    // The one of the style goes away: of two on a window the last one made is seen, and Plasma makes its own at every opening
    for (const QObject *maker : qApp->children()) {
        const auto shadows = maker->findChildren<KWindowShadow *>(Qt::FindDirectChildrenOnly);
        for (KWindowShadow *shadow : shadows) {
            if (shadow->window() == m_window && shadow->isCreated()) {
                shadow->destroy();
            }
        }
    }

    const Qt::Edges borders = m_window->borders();
    const auto margin = [&](Qt::Edge edge, qreal drop) {
        return borders.testFlag(edge) ? std::max(1, int(std::ceil(m_blur + drop))) : 0;
    };
    const QMargins margins(margin(Qt::LeftEdge, 0), margin(Qt::TopEdge, -m_drop), margin(Qt::RightEdge, 0), margin(Qt::BottomEdge, m_drop));
    // (as far as the corner is felt along the sides)
    const int reach = int(std::ceil(m_radius + m_blur + std::abs(m_drop)));

    // One corner at a time, always drawn as the one at the top left and then turned over
    const auto corner = [&](bool right, bool bottom) -> KWindowShadowTile::Ptr {
        const int h = right ? margins.right() : margins.left();
        const int v = bottom ? margins.bottom() : margins.top();
        if (h == 0 || v == 0) {
            return nullptr;
        }
        auto tile = KWindowShadowTile::Ptr::create();
        const QImage image = shadowOf(QSize(h + reach, v + reach), QPointF(h, v), m_radius, m_blur, bottom ? -m_drop : m_drop, m_shade);
        tile->setImage(image.flipped((right ? Qt::Horizontal : Qt::Orientations()) | (bottom ? Qt::Vertical : Qt::Orientations())));
        return tile;
    };
    const auto side = [&](Qt::Edge edge) -> KWindowShadowTile::Ptr {
        const bool upright = edge == Qt::LeftEdge || edge == Qt::RightEdge;
        const bool far = edge == Qt::RightEdge || edge == Qt::BottomEdge;
        const int m = edge == Qt::LeftEdge ? margins.left() : edge == Qt::RightEdge ? margins.right() : edge == Qt::TopEdge ? margins.top() : margins.bottom();
        if (m == 0) {
            return nullptr;
        }
        // (a piece from far along the side)
        const QImage image = upright ? shadowOf(QSize(m, 1), QPointF(m, -100000), 0, m_blur, 0, m_shade)
                                     : shadowOf(QSize(1, m), QPointF(-100000, m), 0, m_blur, far ? -m_drop : m_drop, m_shade);
        auto tile = KWindowShadowTile::Ptr::create();
        tile->setImage(far ? image.flipped(upright ? Qt::Horizontal : Qt::Vertical) : image);
        return tile;
    };

    m_shadow = std::make_unique<KWindowShadow>();
    m_shadow->setTopLeftTile(corner(false, false));
    m_shadow->setTopRightTile(corner(true, false));
    m_shadow->setBottomLeftTile(corner(false, true));
    m_shadow->setBottomRightTile(corner(true, true));
    m_shadow->setLeftTile(side(Qt::LeftEdge));
    m_shadow->setTopTile(side(Qt::TopEdge));
    m_shadow->setRightTile(side(Qt::RightEdge));
    m_shadow->setBottomTile(side(Qt::BottomEdge));
    m_shadow->setPadding(margins);
    m_shadow->setWindow(m_window);
    m_shadow->create();
}

QRectF RoundWindow::outlineOf(QSizeF window, Qt::Edges borders, qreal radius)
{
    const auto beyond = [&](Qt::Edge edge) {
        return borders.testFlag(edge) ? 0 : std::ceil(radius);
    };
    return QRectF(QPointF(0, 0), window).adjusted(-beyond(Qt::LeftEdge), -beyond(Qt::TopEdge), beyond(Qt::RightEdge), beyond(Qt::BottomEdge));
}

QRegion RoundWindow::regionOf(const QRectF &outline, qreal radius, QSize window)
{
    const QRect all = outline.toAlignedRect();
    const qreal r = std::min({radius, outline.width() / 2, outline.height() / 2});
    QRegion region;
    for (int i = 0; i < std::ceil(r); ++i) {
        // (measured on the outer side of the line, so that no point is only half inside)
        const qreal dy = r - i;
        const int in = int(std::ceil(r - std::sqrt(std::max<qreal>(0, r * r - dy * dy))));
        const int w = all.width() - 2 * in;
        if (w > 0) {
            region += QRect(all.left() + in, all.top() + i, w, 1);
            region += QRect(all.left() + in, all.bottom() - i, w, 1);
        }
    }
    const int corner = int(std::ceil(r));
    region += all.adjusted(0, corner, 0, -corner);
    return region & QRect(QPoint(0, 0), window);
}

QImage RoundWindow::shadowOf(QSize size, QPointF margins, qreal radius, qreal blur, qreal drop, const QColor &colour)
{
    QImage image(size, QImage::Format_ARGB32_Premultiplied);
    // A soft edge that is gone at `blur` from it
    const auto edge = [&](qreal in) {
        constexpr qreal rest = 0.0139; // (of the bell at 2.2 times its width)
        const qreal a = 0.5 * std::erfc(-in / (std::max<qreal>(blur, 0.1) / 2.2) / M_SQRT2);
        return std::clamp((a - rest) / (1 - 2 * rest), 0.0, 1.0);
    };
    for (int y = 0; y < size.height(); ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        const qreal py = y + 0.5 - margins.y();
        const qreal down = edge(py - drop);
        for (int x = 0; x < size.width(); ++x) {
            const qreal px = x + 0.5 - margins.x();
            // Nothing under the window: it is of glass
            const qreal cx = std::max<qreal>(radius - px, 0);
            const qreal cy = std::max<qreal>(radius - py, 0);
            const qreal out = cx > 0 && cy > 0 ? std::hypot(cx, cy) - radius : std::max(-px, -py);
            const qreal a = colour.alphaF() * edge(px) * down * std::clamp(out + 0.5, 0.0, 1.0);
            const auto part = [&](float c) {
                return int(std::lround(c * a * 255));
            };
            line[x] = qRgba(part(colour.redF()), part(colour.greenF()), part(colour.blueF()), int(std::lround(a * 255)));
        }
    }
    return image;
}

} // namespace NgNotify

#include "moc_roundwindow.cpp"
