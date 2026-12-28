/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import plasma.applet.org.morzilla.ngnotify

T.AbstractButton {
    id: button

    property bool strong: false
    property bool bare: false
    property bool round: false
    property bool lock: false
    property string symbol
    property string tail
    property string hint
    // no wider than this: a longer text ends in dots
    property real most: Infinity
    readonly property real around: NgLook.px(bare ? 16 : 26) + (symbol.length > 0 ? NgLook.px(14) + row.spacing : 0) + (lock || tail.length > 0 ? NgLook.px(12) + row.spacing : 0)

    implicitHeight: NgLook.px(32)
    implicitWidth: round ? implicitHeight : Math.min(most, Math.ceil(words.implicitWidth) + around)
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : 0.5
    Accessible.name: text
    Accessible.description: hint
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    PC3.ToolTip.text: round ? text : hint
    PC3.ToolTip.visible: PC3.ToolTip.text.length > 0 && hovered && enabled && !down
    PC3.ToolTip.delay: Kirigami.Units.toolTipDelay

    background: NgSelection {
        function shown(of: color): color {
            return button.strong ? (button.hovered ? Qt.alpha(of, Math.min(1, of.a + 0.14)) : of) : button.hovered || button.down ? (button.bare ? NgLook.hover : NgLook.keyHover) : button.bare ? "transparent" : NgLook.key;
        }
        radius: height / 2
        from: shown(NgLook.chosen)
        to: shown(NgLook.chosenEnd)
        border.width: button.visualFocus ? Math.max(1, NgLook.px(1.5)) : button.bare || button.strong ? 0 : 1
        border.color: button.visualFocus ? NgLook.chosenEdge : NgLook.keyRim
    }
    contentItem: Item {
        Row {
            id: row
            anchors.centerIn: parent
            spacing: NgLook.px(6)
            Kirigami.Icon {
                visible: button.symbol.length > 0
                width: NgLook.px(button.round ? 16 : 14)
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: button.symbol.startsWith("sign-") ? NgHistory.sign(button.symbol) : button.symbol
                isMask: true
                color: button.strong ? NgLook.chosenInk : NgLook.ink
                roundToIconSize: false
            }
            NgLabel {
                id: words
                width: Math.min(Math.ceil(implicitWidth), button.width - button.around)
                visible: !button.round && text.length > 0
                anchors.verticalCenter: parent.verticalCenter
                text: button.text
                color: button.bare && !button.hovered && !button.down ? NgLook.accent : button.strong ? NgLook.chosenInk : NgLook.ink
                font.pixelSize: NgLook.px(12.5)
                font.weight: button.strong ? Font.DemiBold : Font.Normal
            }
            Kirigami.Icon {
                visible: button.lock || button.tail.length > 0
                width: NgLook.px(12)
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: button.lock ? "lock-symbolic" : button.tail
                isMask: true
                color: button.strong ? NgLook.chosenInk : NgLook.soft
                roundToIconSize: false
            }
        }
    }
}
