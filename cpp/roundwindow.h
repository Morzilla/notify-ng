/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The menu's own round corners. Plasma gives every popup the shape of its style: the ground it paints, the part of the
// desktop that is blurred and the shadow around. Here the three of them are made again for this window alone, rounder.
// Where that cannot be done (a window of another kind, X11) nothing is touched and `active` stays false.

#pragma once

#include <QColor>
#include <QPointer>
#include <QQuickItem>
#include <QRegion>

#include <Plasma/Theme>

#include <memory>

class KWindowShadow;
namespace PlasmaQuick
{
class PlasmaWindow;
}

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

class RoundWindow : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY wanted)
    Q_PROPERTY(QColor shade MEMBER m_shade NOTIFY wanted)
    /** How far the shadow fades, and how much lower than the window it lies. */
    Q_PROPERTY(qreal blur MEMBER m_blur NOTIFY wanted)
    Q_PROPERTY(qreal drop MEMBER m_drop NOTIFY wanted)
    Q_PROPERTY(bool active READ active NOTIFY activeChanged)
    /** What lies behind the window is blurred. Where it is not, glass would show it sharp. */
    Q_PROPERTY(bool blurred READ blurred NOTIFY blurredChanged)
    /** The shape, in the window. On a side that touches the panel or the screen it goes on beyond the edge: no corners there. */
    Q_PROPERTY(QRectF outline READ outline NOTIFY outlineChanged)

public:
    explicit RoundWindow(QQuickItem *parent = nullptr);
    ~RoundWindow() override;

    bool active() const;
    bool blurred() const;
    QRectF outline() const;

    static QRectF outlineOf(QSizeF window, Qt::Edges borders, qreal radius);
    /** The whole points inside the shape: what is blurred must not look out from under a smooth corner. */
    static QRegion regionOf(const QRectF &outline, qreal radius, QSize window);
    /** The shadow of a window without end to the right and below, from `margins` outside of its corner; empty under the window. */
    static QImage shadowOf(QSize size, QPointF margins, qreal radius, qreal blur, qreal drop, const QColor &colour);

Q_SIGNALS:
    void wanted();
    void activeChanged();
    void blurredChanged();
    void outlineChanged();

protected:
    void itemChange(ItemChange change, const ItemChangeData &data) override;

private Q_SLOTS:
    void shape();
    void castShadow();

private:
    void take(QQuickWindow *window);
    void release();

    Plasma::Theme m_theme;
    QPointer<PlasmaQuick::PlasmaWindow> m_window;
    QPointer<QQuickItem> m_ground;
    std::unique_ptr<KWindowShadow> m_shadow;
    QRectF m_outline;
    QColor m_shade;
    qreal m_radius = 0;
    qreal m_blur = 0;
    qreal m_drop = 0;
    bool m_blurred = true;
};

} // namespace NgNotify
