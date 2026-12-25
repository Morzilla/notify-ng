/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// "Choose when": a day and a time, a step at a time, with the keyboard, the wheel or the pointer.

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

ColumnLayout {
    id: when

    // from today
    property int day: 0
    // of the day, in steps of a quarter of an hour
    property int quarter: 0
    readonly property real moment: {
        const now = new Date();
        return new Date(now.getFullYear(), now.getMonth(), now.getDate() + day, Math.floor(quarter / 4), quarter % 4 * 15).getTime();
    }
    property real now: Date.now()
    readonly property bool past: moment <= now
    signal chosen(real moment)

    // the next full hour but one: a moment that makes sense as it is
    function begin() {
        now = Date.now();
        const next = new Date(now + 2 * 3600000);
        day = next.getDate() === new Date(now).getDate() ? 0 : 1;
        quarter = next.getHours() * 4;
    }
    function enter() {
        days.forceActiveFocus(Qt.TabFocusReason);
    }
    function turn(by: int) {
        const all = day * 96 + quarter + by;
        if (all >= 0 && all < 366 * 96) {
            day = Math.floor(all / 96);
            quarter = all % 96;
        }
    }

    spacing: NgLook.px(8)

    component Step: T.Control {
        id: step
        property string label
        property string shown
        signal turned(int by)
        Layout.fillWidth: true
        implicitHeight: NgLook.px(34)
        focusPolicy: Qt.TabFocus
        Accessible.role: Accessible.SpinBox
        Accessible.focusable: true
        Accessible.name: label + ", " + shown
        Keys.onPressed: event => {
            const by = event.key === Qt.Key_Right || event.key === Qt.Key_Plus ? 1 : event.key === Qt.Key_Left || event.key === Qt.Key_Minus ? -1 : 0;
            if (by) {
                turned(by);
                event.accepted = true;
            }
        }
        background: Rectangle {
            radius: height / 2
            color: NgLook.control
            border.width: step.visualFocus ? Math.max(1, NgLook.px(1.5)) : 1
            border.color: step.visualFocus ? NgLook.chosenEdge : NgLook.rim
        }
        WheelHandler {
            property real left: 0
            onWheel: event => {
                left += event.angleDelta.y;
                while (Math.abs(left) >= 120) {
                    step.turned(left > 0 ? 1 : -1);
                    left -= Math.sign(left) * 120;
                }
            }
        }
        contentItem: Item {
            NgButton {
                round: true
                bare: true
                focusPolicy: Qt.NoFocus
                implicitHeight: parent.height
                autoRepeat: true
                symbol: "go-previous-symbolic"
                text: NgHistory.t("Earlier", "Prima")
                onClicked: step.turned(-1)
            }
            NgLabel {
                anchors.centerIn: parent
                text: step.shown
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
            NgButton {
                anchors.right: parent.right
                round: true
                bare: true
                focusPolicy: Qt.NoFocus
                implicitHeight: parent.height
                autoRepeat: true
                symbol: "go-next-symbolic"
                text: NgHistory.t("Later", "Dopo")
                onClicked: step.turned(1)
            }
        }
    }
    Step {
        id: days
        label: NgHistory.t("Day", "Giorno")
        shown: {
            const name = NgHistory.shortDay(when.moment);
            return name.slice(0, 1).toUpperCase() + name.slice(1);
        }
        onTurned: by => when.day = Math.max(0, Math.min(365, when.day + by))
    }
    RowLayout {
        spacing: NgLook.px(8)
        Step {
            label: NgHistory.t("Hour", "Ora")
            shown: String(Math.floor(when.quarter / 4)).padStart(2, "0")
            onTurned: by => when.turn(4 * by)
        }
        Step {
            label: NgHistory.t("Minutes", "Minuti")
            shown: String(when.quarter % 4 * 15).padStart(2, "0")
            onTurned: by => when.turn(by)
        }
    }
    NgLabel {
        Layout.fillWidth: true
        visible: when.past
        small: true
        color: NgLook.amber
        text: NgHistory.t("That moment is over.", "Quel momento è già passato.")
    }
    NgButton {
        Layout.fillWidth: true
        strong: true
        enabled: !when.past
        text: NgHistory.t("Remind me then", "Ricordamelo")
        onClicked: when.chosen(when.moment)
    }
}
