/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The speed of a job in a band that is its progress too: the curve comes as far as the job, the rest of the band is what
// is left. The speed of now is written in its corner, and is the dashed line across.

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Item {
    id: band

    required property var track
    property string figure
    property bool paused: false
    readonly property real radius: NgLook.px(12)

    implicitHeight: NgLook.px(64)
    Accessible.role: Accessible.Chart
    Accessible.name: NgHistory.t("Speed", "Velocità") + " " + speed.text

    Item {
        id: shape
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        Rectangle {
            anchors.fill: parent
            radius: band.radius
            color: "black"
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: band.radius
        color: NgLook.line
        opacity: 0.6
    }
    Item {
        id: chart
        anchors.fill: parent
        opacity: band.paused ? 0.5 : 1
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        // (room above the curve for what is written there)
        readonly property real scaleTop: Math.max(1, (band.track?.top ?? 0) * 1.75)
        readonly property var line: {
            const v = band.track?.values ?? [], out = [];
            const at = i => Qt.point(i / 100 * width, height * (1 - v[Math.max(0, Math.min(v.length - 1, i))] / scaleTop));
            // (through the speeds, smooth: Catmull-Rom, a few steps between two of them)
            for (let i = 0; i + 1 < v.length; ++i) {
                const a = at(i - 1), b = at(i), c = at(i + 1), d = at(i + 2);
                for (let k = 0; k < 4; ++k) {
                    const t = k / 4;
                    out.push(Qt.point(b.x + (c.x - b.x) * t, Math.min(height, b.y + (c.y - a.y) / 2 * t + (2 * a.y - 5 * b.y + 4 * c.y - d.y) / 2 * t * t + (3 * b.y - a.y - 3 * c.y + d.y) / 2 * t * t * t)));
                }
            }
            if (v.length > 0) {
                out.push(at(v.length - 1));
            }
            return out;
        }
        readonly property real end: line.length > 0 ? line[line.length - 1].x : 0

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x2: Math.max(1, chart.end)
                    GradientStop {
                        position: 0
                        color: Qt.alpha(NgLook.first, 0.62)
                    }
                    GradientStop {
                        position: 1
                        color: Qt.alpha(NgLook.second, 0.78)
                    }
                }
                PathPolyline {
                    path: chart.line.length > 1 ? [Qt.point(0, chart.height)].concat(chart.line, [Qt.point(chart.end, chart.height)]) : []
                }
            }
            ShapePath {
                strokeColor: NgLook.second
                strokeWidth: Math.max(1.5, NgLook.px(2))
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                PathPolyline {
                    path: chart.line
                }
            }
            // the speed of now, in what is left
            ShapePath {
                strokeColor: band.paused || !(band.track?.speed > 0) ? "transparent" : Qt.alpha(NgLook.ink, 0.35)
                strokeWidth: 1
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 3]
                fillColor: "transparent"
                startX: chart.end
                startY: chart.line.length > 0 ? chart.line[chart.line.length - 1].y : 0
                PathLine {
                    x: chart.width
                    relativeY: 0
                }
            }
        }
        Rectangle {
            x: Math.round(chart.end)
            width: 1
            height: parent.height
            color: NgLook.second
        }
    }
    NgFigure {
        x: NgLook.px(11)
        y: NgLook.px(4)
        visible: band.figure.length > 0
        value: band.figure
        unit: "%"
        size: 18
        tint: NgLook.accent
        Accessible.ignored: true
    }
    NgLabel {
        id: speed
        anchors {
            top: parent.top
            right: parent.right
            topMargin: NgLook.px(7)
            rightMargin: NgLook.px(11)
        }
        small: true
        color: NgLook.ink
        visible: !band.paused && (band.track?.speed ?? 0) > 0
        text: KCoreAddons.Format.formatByteSize(band.track?.speed ?? 0) + "/s"
        font.features: ({ "tnum": 1 })
    }
}
