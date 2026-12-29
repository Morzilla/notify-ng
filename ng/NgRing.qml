/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The icon of the program that is at work, with how far it is around it.

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Item {
    id: ring

    required property var entry
    readonly property real thickness: Math.max(2, NgLook.px(3.5))
    property real done: Math.max(0, Math.min(100, entry.progress ?? 0))
    Behavior on done {
        NumberAnimation {
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
        }
    }

    implicitWidth: NgLook.px(46)
    implicitHeight: implicitWidth
    Accessible.ignored: true

    component Arc: PathAngleArc {
        centerX: ring.width / 2
        centerY: ring.height / 2
        radiusX: (ring.width - ring.thickness) / 2
        radiusY: radiusX
        startAngle: -90
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: ring.thickness
            strokeColor: NgLook.line
            fillColor: "transparent"
            Arc {
                sweepAngle: 360
            }
        }
        ShapePath {
            strokeWidth: ring.thickness
            strokeColor: ring.done > 0 ? (ring.entry.running ? NgLook.first : NgLook.soft) : "transparent"
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            Arc {
                sweepAngle: 3.6 * Math.max(2, ring.done)
            }
        }
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: NgLook.px(24)
        height: width
        source: ring.entry.icon || "edit-copy"
        fallback: "edit-copy"
        roundToIconSize: false
    }
}
