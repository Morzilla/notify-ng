/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// A button over the list that is on or off: a category with its sign and its colour, "3 new", "To do".

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import plasma.applet.org.morzilla.ngnotify

T.AbstractButton {
    id: chip

    property bool on: false
    // a dot: there is something new
    property bool news: false
    // it comes before the text, not after it
    property bool newsFirst: false
    property color tint: NgLook.accent
    // of the file in this folder, without its ending
    property string sign
    // it opens a menu
    property bool drops: false
    property string hint
    property real high: 30
    // (a category that is on keeps its own colour)
    readonly property bool plain: Qt.colorEqual(tint, NgLook.accent)
    readonly property color letters: on && plain ? NgLook.chosenInk : NgLook.ink

    implicitHeight: NgLook.px(high)
    implicitWidth: Math.ceil(row.implicitWidth) + NgLook.px(sign || newsFirst && news ? 19 : 21)
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    checkable: false
    Accessible.role: drops ? Accessible.ButtonMenu : Accessible.CheckBox
    Accessible.checkable: !drops
    Accessible.checked: on
    Accessible.name: news && !newsFirst ? text + ", " + NgHistory.t("something new", "qualcosa di nuovo") : text
    Accessible.description: hint
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    PC3.ToolTip.text: hint
    PC3.ToolTip.visible: hint.length > 0 && hovered && !down
    PC3.ToolTip.delay: Kirigami.Units.toolTipDelay

    background: NgSelection {
        readonly property bool plain: chip.plain
        function shown(of: color): color {
            return chip.on ? (plain ? of : NgLook.over(Qt.alpha(chip.tint, NgLook.dark ? 0.24 : 0.17), NgLook.key)) : chip.hovered || chip.down ? NgLook.keyHover : NgLook.key;
        }
        radius: height / 2
        from: shown(NgLook.chosen)
        to: shown(NgLook.chosenEnd)
        border.width: chip.visualFocus ? Math.max(1, NgLook.px(1.5)) : 1
        border.color: chip.visualFocus ? NgLook.chosenEdge : chip.on ? (plain ? "transparent" : Qt.alpha(chip.tint, 0.8)) : NgLook.keyRim
    }
    component Dot: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: NgLook.px(7)
        height: width
        radius: width / 2
        color: chip.on && chip.plain ? chip.letters : chip.tint
    }
    contentItem: Item {
        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round((parent.width - width) / 2)
            spacing: NgLook.px(5)
            Kirigami.Icon {
                visible: chip.sign.length > 0
                width: NgLook.px(14)
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: NgHistory.sign(chip.sign)
                isMask: true
                color: chip.on && chip.plain ? chip.letters : chip.tint
                roundToIconSize: false
            }
            Dot {
                visible: chip.news && chip.newsFirst
            }
            NgLabel {
                visible: text.length > 0
                anchors.verticalCenter: parent.verticalCenter
                text: chip.text
                color: chip.letters
                font.pixelSize: NgLook.px(12.5)
            }
            Dot {
                visible: chip.news && !chip.newsFirst
            }
            Kirigami.Icon {
                visible: chip.drops
                width: NgLook.px(12)
                height: width
                anchors.verticalCenter: parent.verticalCenter
                source: "arrow-down-symbolic"
                isMask: true
                color: chip.on && chip.plain ? chip.letters : NgLook.soft
                roundToIconSize: false
            }
        }
    }
}
