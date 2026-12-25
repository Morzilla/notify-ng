/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// How full something is: now, the most it has been (fainter), and the mark where it is too much.

import QtQuick
import org.kde.kirigami as Kirigami
import plasma.applet.org.kde.plasma.notifications

Item {
    id: gauge

    property real now
    property real peak: 0
    property real mark: 0
    property bool wrong: false

    implicitHeight: NgLook.px(6)

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: NgLook.line
    }
    Rectangle {
        width: parent.width * Math.min(100, gauge.peak) / 100
        height: parent.height
        radius: height / 2
        color: NgLook.line
        visible: gauge.peak > gauge.now
    }
    Rectangle {
        width: Math.max(height, parent.width * Math.min(100, gauge.now) / 100)
        height: parent.height
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: gauge.wrong ? Qt.alpha(NgLook.amber, 0.75) : NgLook.first
            }
            GradientStop {
                position: 1
                color: gauge.wrong ? NgLook.amber : NgLook.second
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Kirigami.Units.longDuration
                easing.type: Easing.OutCubic
            }
        }
    }
    Rectangle {
        visible: gauge.mark > 0
        x: Math.round(parent.width * gauge.mark / 100 - width / 2)
        y: -NgLook.px(3)
        width: NgLook.px(2)
        height: parent.height + NgLook.px(6)
        radius: width / 2
        color: NgLook.ink
        opacity: 0.8
    }
}
