/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.kde.plasma.notifications

T.Switch {
    id: toggle
    implicitWidth: NgLook.px(44)
    implicitHeight: NgLook.px(26)
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5
    Accessible.name: text
    indicator: Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: toggle.checked ? Qt.alpha(NgLook.first, 0.92) : toggle.hovered ? NgLook.chosen : NgLook.control
        border.width: toggle.visualFocus ? Math.max(1, NgLook.px(1.5)) : 1
        border.color: toggle.visualFocus ? NgLook.chosenEdge : NgLook.rim
        Rectangle {
            readonly property real gap: NgLook.px(4)
            width: height
            height: parent.height - 2 * gap
            y: gap
            x: toggle.checked ? parent.width - width - gap : gap
            radius: height / 2
            color: toggle.checked ? "#f3f6ff" : NgLook.soft
            Behavior on x {
                NumberAnimation {
                    duration: Kirigami.Units.shortDuration
                }
            }
        }
    }
    contentItem: null
}
