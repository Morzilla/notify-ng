/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

T.Switch {
    id: toggle
    implicitWidth: NgLook.px(44)
    implicitHeight: NgLook.px(26)
    hoverEnabled: true
    opacity: enabled ? 1 : 0.5
    Accessible.name: text
    indicator: NgSelection {
        function shown(of: color): color {
            return toggle.checked ? Qt.alpha(of, 0.92) : toggle.hovered ? NgLook.keyHover : NgLook.key;
        }
        anchors.fill: parent
        radius: height / 2
        from: shown(NgLook.first)
        to: shown(NgLook.second)
        border.width: toggle.visualFocus ? Math.max(1, NgLook.px(1.5)) : 1
        border.color: toggle.visualFocus ? NgLook.chosenEdge : NgLook.keyRim
        Rectangle {
            readonly property real gap: NgLook.px(4)
            width: height
            height: parent.height - 2 * gap
            y: gap
            x: toggle.checked ? parent.width - width - gap : gap
            radius: height / 2
            color: toggle.checked ? NgLook.knob : NgLook.soft
            Behavior on x {
                NumberAnimation {
                    duration: Kirigami.Units.shortDuration
                }
            }
        }
    }
    contentItem: null
}
