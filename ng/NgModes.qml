/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Over the windows, or beside them: the choice at hand in the heading of the column.

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: modes

    property bool reserves: false
    property bool mirrored: false
    signal chosen(bool reserves)

    implicitWidth: NgLook.px(72)
    implicitHeight: NgLook.px(32)
    radius: height / 2
    color: NgLook.control
    border.width: 1
    border.color: NgLook.rim
    Accessible.role: Accessible.Grouping
    Accessible.name: NgHistory.t("Where the column lies", "Dove sta la colonna")

    Rectangle {
        x: modes.reserves ? parent.width - width - y : y
        y: NgLook.px(3)
        width: parent.width / 2 - y
        height: parent.height - 2 * y
        radius: height / 2
        color: NgLook.pillOn
        border.width: 1
        border.color: NgLook.chosenRim
        Behavior on x {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    Repeater {
        model: 2
        delegate: T.RadioButton {
            id: one
            required property int index
            readonly property bool reserves: index === 1
            x: index * modes.width / 2
            width: modes.width / 2
            height: modes.height
            hoverEnabled: true
            focusPolicy: Qt.TabFocus
            checked: modes.reserves === reserves
            text: reserves ? NgHistory.t("Narrow the desktop: it stays open beside the windows", "Restringe il desktop: resta aperta accanto alle finestre")
                : NgHistory.t("Over the windows: it closes with a click elsewhere", "Sopra le finestre: si chiude con un clic fuori")
            Accessible.name: text
            onClicked: {
                checked = Qt.binding(() => modes.reserves === reserves);
                modes.chosen(reserves);
            }
            Keys.onReturnPressed: click()
            Keys.onEnterPressed: click()

            PC3.ToolTip.text: text
            PC3.ToolTip.visible: hovered && !down
            PC3.ToolTip.delay: Kirigami.Units.toolTipDelay

            background: Rectangle {
                anchors.fill: parent
                anchors.margins: NgLook.px(3)
                radius: height / 2
                color: one.hovered && !one.checked ? NgLook.hover : "transparent"
                border.width: one.visualFocus ? Math.max(1, NgLook.px(1.5)) : 0
                border.color: NgLook.chosenEdge
            }
            contentItem: Item {
                NgSign {
                    anchors.centerIn: parent
                    width: NgLook.px(20)
                    height: NgLook.px(14)
                    reserves: one.reserves
                    mirrored: modes.mirrored
                    ink: one.checked ? NgLook.ink : NgLook.soft
                    fill: one.checked ? NgLook.accent : NgLook.soft
                }
            }
        }
    }
}
