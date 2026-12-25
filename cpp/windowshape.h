/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// How round the corners of Plasma's popups are. The light in the glass goes up to the edge of the window and must have
// the same corners; no property says it, so it is measured on the shape the Plasma style gives.
#pragma once

#include <QColor>
#include <QObject>
#include <QtQmlIntegration>

namespace KSvg
{
class FrameSvg;
}
class QRegion;

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

class WindowShape : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString imagePath READ imagePath WRITE setImagePath NOTIFY imagePathChanged)
    Q_PROPERTY(int radius READ radius NOTIFY radiusChanged)
    /** What the style paints under the menu, in the middle of its ground. */
    Q_PROPERTY(QColor ground READ ground NOTIFY groundChanged)

public:
    explicit WindowShape(QObject *parent = nullptr);

    QString imagePath() const;
    void setImagePath(const QString &path);
    int radius() const;
    QColor ground() const;

    static int radiusOf(const QRegion &shape);

Q_SIGNALS:
    void imagePathChanged();
    void radiusChanged();
    void groundChanged();

private:
    void measure();

    KSvg::FrameSvg *m_frame;
    QColor m_ground = Qt::transparent;
    int m_radius = 0;
};

} // namespace NgNotify
