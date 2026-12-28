/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// A line of a menu of the column (see NgMenu).

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

T.AbstractButton {
    id: line

    // { id, text, sign or icon, tint, tail, mark ("down", "up", "check"), box (true or false), inner, rule }
    required property var what

    implicitHeight: (what.rule ? NgLook.px(11) : 0) + NgLook.px(what.inner ? 30 : 32)
    topPadding: what.rule ? NgLook.px(11) : 0
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    Accessible.role: what.box !== undefined ? Accessible.CheckBox : what.mark === "check" ? Accessible.RadioButton : Accessible.MenuItem
    Accessible.checkable: what.box !== undefined || what.mark === "check"
    Accessible.checked: what.box === true || what.mark === "check"
    Accessible.name: [what.text, what.said ?? what.tail].filter(Boolean).join(", ")
    Accessible.description: what.mark === "down" ? NgHistory.t("Closed", "Chiuso") : what.mark === "up" ? NgHistory.t("Open", "Aperto") : ""
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    readonly property bool lit: hovered || visualFocus || down
    readonly property color letters: lit ? NgLook.chosenInk : NgLook.ink

    background: Item {
        Rectangle {
            visible: !!line.what.rule
            x: NgLook.px(10)
            y: NgLook.px(5)
            width: parent.width - 2 * x
            height: 1
            color: NgLook.line
        }
        NgSelection {
            anchors.fill: parent
            anchors.topMargin: line.topPadding
            visible: line.lit
            radius: NgLook.px(10)
            edged: line.visualFocus
        }
    }
    contentItem: Item {
        Kirigami.Icon {
            id: sign
            visible: source.toString().length > 0
            x: NgLook.px(line.what.inner ? 36 : 10)
            anchors.verticalCenter: parent.verticalCenter
            width: NgLook.px(16)
            height: width
            source: line.what.sign ? NgHistory.sign(line.what.sign) : line.what.icon ?? ""
            fallback: "preferences-desktop-notification-symbolic"
            isMask: !!line.what.sign || NgHistory.isPlain(String(source))
            color: line.lit && ThemeAccent.full ? NgLook.chosenInk : line.what.tint ?? line.letters
            roundToIconSize: false
        }
        NgLabel {
            anchors.verticalCenter: parent.verticalCenter
            x: sign.visible ? sign.x + sign.width + NgLook.px(10) : NgLook.px(line.what.inner ? 36 : 10)
            width: ends.x - x - NgLook.px(8)
            text: line.what.text
            color: line.letters
        }
        Row {
            id: ends
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width - width - NgLook.px(10)
            spacing: NgLook.px(8)
            NgLabel {
                anchors.verticalCenter: parent.verticalCenter
                visible: text.length > 0
                small: true
                text: line.what.tail ?? ""
                color: line.lit ? line.letters : NgLook.soft
                font.features: ({ "tnum": 1 })
            }
            Kirigami.Icon {
                visible: !!line.what.mark
                anchors.verticalCenter: parent.verticalCenter
                width: NgLook.px(14)
                height: width
                source: line.what.mark === "check" ? NgHistory.sign("sign-check") : line.what.mark ? "arrow-" + line.what.mark + "-symbolic" : ""
                isMask: true
                color: line.lit || line.what.mark === "check" ? line.letters : NgLook.soft
                roundToIconSize: false
            }
            NgSelection {
                visible: line.what.box !== undefined
                anchors.verticalCenter: parent.verticalCenter
                width: NgLook.px(17)
                height: width
                radius: NgLook.px(5)
                from: line.what.box ? NgLook.chosen : "transparent"
                to: line.what.box ? NgLook.chosenEnd : "transparent"
                border.width: Math.max(1, NgLook.px(1.5))
                border.color: line.lit ? line.letters : line.what.box ? NgLook.accent : NgLook.soft
                Kirigami.Icon {
                    visible: !!line.what.box
                    anchors.centerIn: parent
                    width: NgLook.px(13)
                    height: width
                    source: NgHistory.sign("sign-check")
                    isMask: true
                    color: line.lit ? line.letters : NgLook.chosenInk
                    roundToIconSize: false
                }
            }
        }
    }
}
