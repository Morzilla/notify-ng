/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "windowshape.h"

#include <KSvg/FrameSvg>

#include <QImage>
#include <QPixmap>
#include <QRegion>

#include <cmath>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

WindowShape::WindowShape(QObject *parent)
    : QObject(parent)
    , m_frame(new KSvg::FrameSvg(this))
{
    connect(m_frame, &KSvg::Svg::repaintNeeded, this, &WindowShape::measure);
}

QString WindowShape::imagePath() const
{
    return m_frame->imagePath();
}

void WindowShape::setImagePath(const QString &path)
{
    if (path != imagePath()) {
        m_frame->setImagePath(path);
        Q_EMIT imagePathChanged();
        measure();
    }
}

int WindowShape::radius() const
{
    return m_radius;
}

QColor WindowShape::ground() const
{
    return m_ground;
}

int WindowShape::radiusOf(const QRegion &shape)
{
    const QRect box = shape.boundingRect();
    if (box.isEmpty()) {
        return 0;
    }
    // The first line that starts at the very edge. The last bit of an arc is flatter than a pixel, about the square root
    // of the radius: it is added back
    for (const QRect &r : shape) {
        if (r.left() == box.left()) {
            const double lines = r.top() - box.top();
            return lines < 1 ? 0 : int(std::lround(lines + 0.5 + std::sqrt(lines + 0.25)));
        }
    }
    return 0;
}

void WindowShape::measure()
{
    m_frame->resizeFrame(QSizeF(300, 300));
    const int radius = radiusOf(m_frame->mask());
    if (radius != m_radius) {
        m_radius = radius;
        Q_EMIT radiusChanged();
    }
    const QColor ground = m_frame->framePixmap().toImage().pixelColor(150, 150);
    if (ground.isValid() && ground != m_ground) {
        m_ground = ground;
        Q_EMIT groundChanged();
    }
}

} // namespace NgNotify

#include "moc_windowshape.cpp"
