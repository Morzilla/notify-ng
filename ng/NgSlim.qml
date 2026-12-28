/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What goes on or waits for him, in one line: while he looks for something it is still there, but not in the way.

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import plasma.applet.org.morzilla.ngnotify

T.AbstractButton {
    id: slim

    required property var entry
    readonly property bool runs: entry.progress !== undefined

    implicitHeight: NgLook.px(runs ? 44 : 36)
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    Accessible.name: [entry.wrong ? NgHistory.t("Error", "Errore") : "", entry.title, entry.sub, value.text].filter(Boolean).join(", ")
    Accessible.description: NgHistory.t("Back to the list", "Torna all’elenco")
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    background: Rectangle {
        radius: NgLook.px(14)
        border.width: slim.visualFocus ? Math.max(1, NgLook.px(1.5)) : 1
        border.color: slim.visualFocus ? NgLook.chosenEdge : slim.entry.wrong ? Qt.alpha(NgLook.amber, 0.7) : NgLook.rim
        gradient: Gradient {
            GradientStop {
                position: 0
                color: NgLook.trayTop
            }
            GradientStop {
                position: 1
                color: NgLook.trayFoot
            }
        }
    }
    contentItem: Item {
        RowLayout {
            x: NgLook.px(14)
            y: NgLook.px(8)
            width: parent.width - 2 * x
            height: NgLook.px(20)
            spacing: NgLook.px(9)
            NgLabel {
                Layout.fillWidth: true
                Layout.maximumWidth: Math.ceil(implicitWidth)
                text: slim.entry.title
                font.weight: Font.DemiBold
            }
            NgLabel {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                small: true
                text: slim.entry.sub ?? ""
                // (whole, or not at all)
                opacity: truncated ? 0 : 1
            }
            NgLabel {
                id: value
                visible: text.length > 0
                text: slim.entry.figure ? slim.entry.figure + " " + (slim.entry.unit ?? "") : ""
                color: slim.entry.wrong ? NgLook.amber : NgLook.accent
            }
        }
        NgGauge {
            visible: slim.runs
            x: NgLook.px(14)
            y: parent.height - height - NgLook.px(6)
            width: parent.width - 2 * x
            now: slim.entry.progress ?? 0
        }
    }
}
