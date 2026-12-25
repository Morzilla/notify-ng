/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// An entry that is only a memory: a line, with its text when one opens it.

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.kde.plasma.notifications

T.AbstractButton {
    id: line

    required property var entry
    required property Item page
    readonly property bool more: (entry.sub ?? "").length > 0 || (entry.buttons ?? []).length > 0
    property bool opened: false

    implicitHeight: Math.max(NgLook.px(34), layout.implicitHeight + NgLook.px(12))
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    Accessible.role: Accessible.ListItem
    Accessible.name: [entry.solved ? NgHistory.t("Solved", "Risolto") : "", entry.title, entry.sub, entry.time].filter(Boolean).join(", ")
    onClicked: {
        if (more) {
            opened = !opened;
        }
    }
    Keys.onReturnPressed: click()
    Keys.onDeletePressed: page.takeAway(entry)
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: line.page.menuFor(line.entry, line)
    }

    background: Rectangle {
        radius: NgLook.px(14)
        color: line.hovered ? NgLook.hover : "transparent"
        border.width: line.visualFocus ? Math.max(1, NgLook.px(1.5)) : 0
        border.color: NgLook.chosenEdge
    }
    contentItem: Item {
        RowLayout {
            id: layout
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: NgLook.px(12)
                rightMargin: NgLook.px(12)
            }
            spacing: NgLook.px(12)
            Item {
                implicitWidth: NgLook.px(20)
                implicitHeight: NgLook.px(20)
                Layout.alignment: Qt.AlignTop
                Rectangle {
                    anchors.fill: parent
                    visible: !!line.entry.solved
                    radius: width / 2
                    color: "transparent"
                    border.width: Math.max(1, NgLook.px(1.3))
                    border.color: NgLook.soft
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: NgLook.px(line.entry.solved ? 12 : 16)
                    height: width
                    source: line.entry.solved ? "checkmark-symbolic" : line.entry.symbol || line.entry.icon || "preferences-desktop-notification-symbolic"
                    isMask: !!line.entry.solved || !!line.entry.symbol
                    color: NgLook.soft
                    roundToIconSize: false
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: NgLook.px(1)
                NgLabel {
                    Layout.fillWidth: true
                    text: line.entry.title
                    color: line.entry.solved ? NgLook.ink : NgLook.soft
                    wrapMode: line.opened ? Text.Wrap : Text.NoWrap
                    maximumLineCount: line.opened ? 3 : 1
                }
                NgLabel {
                    Layout.fillWidth: true
                    small: true
                    visible: text.length > 0 && line.opened
                    text: line.entry.sub ?? ""
                    wrapMode: Text.Wrap
                    maximumLineCount: 12
                }
                Row {
                    visible: line.opened && (line.entry.buttons ?? []).length > 0
                    Layout.topMargin: NgLook.px(4)
                    spacing: NgLook.px(8)
                    Repeater {
                        model: line.opened ? (line.entry.buttons ?? []).length : 0
                        delegate: NgAction {
                            owner: line
                        }
                    }
                }
            }
            Rectangle {
                visible: (line.entry.count ?? 1) > 1
                Layout.alignment: Qt.AlignTop
                implicitWidth: times.implicitWidth + NgLook.px(14)
                implicitHeight: NgLook.px(20)
                radius: height / 2
                color: NgLook.control
                NgLabel {
                    id: times
                    anchors.centerIn: parent
                    small: true
                    text: NgHistory.t("%1 times", "%1 volte").arg(line.entry.count ?? 1)
                }
            }
            NgLabel {
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: NgLook.px(2)
                small: true
                visible: !away.visible
                text: line.entry.time ?? ""
            }
            T.AbstractButton {
                id: away
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: NgLook.px(1)
                visible: line.hovered
                implicitWidth: NgLook.px(18)
                implicitHeight: NgLook.px(18)
                text: NgHistory.t("Remove", "Togli")
                Accessible.name: text
                onClicked: line.page.takeAway(line.entry)
                contentItem: Kirigami.Icon {
                    source: "window-close-symbolic"
                    isMask: true
                    color: away.hovered ? NgLook.ink : NgLook.soft
                }
            }
        }
    }
}
