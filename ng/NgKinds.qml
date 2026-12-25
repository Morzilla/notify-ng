/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// All of them, or one kind alone: conversations, system, files. The signs are those of the rail.

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: kinds

    // the kinds there are, and the one that is chosen ("": all)
    property var there: []
    property string kind
    // those where something came that is not in the list now
    property var news: ({})
    signal chosen(string kind)

    implicitWidth: row.implicitWidth + 2 * row.y
    implicitHeight: NgLook.px(28)
    radius: height / 2
    color: NgLook.control
    border.width: 1
    border.color: NgLook.rim
    Accessible.role: Accessible.Grouping
    Accessible.name: NgHistory.t("What is in the list", "Che cosa c’è nell’elenco")

    function nameOf(kind: string): string {
        return kind === "chat" ? NgHistory.t("Conversations", "Conversazioni") : kind === "system" ? NgHistory.t("System", "Sistema") : kind === "file" ? NgHistory.t("Files", "File") : NgHistory.t("All", "Tutte");
    }

    Row {
        id: row
        x: y
        y: NgLook.px(3)
        Repeater {
            model: ["", "chat", "system", "file"]
            delegate: T.RadioButton {
                id: one
                required property string modelData
                readonly property bool fresh: !!kinds.news[modelData]
                visible: modelData === "" || kinds.there.includes(modelData)
                implicitWidth: modelData === "" ? Math.ceil(word.implicitWidth) + NgLook.px(18) : NgLook.px(28)
                implicitHeight: kinds.height - 2 * row.y
                hoverEnabled: true
                focusPolicy: Qt.TabFocus
                checked: kinds.kind === modelData
                text: kinds.nameOf(modelData)
                Accessible.name: fresh ? text + ", " + NgHistory.t("something new", "qualcosa di nuovo") : text
                onClicked: {
                    checked = Qt.binding(() => kinds.kind === modelData);
                    kinds.chosen(modelData);
                }
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()

                PC3.ToolTip.text: text
                PC3.ToolTip.visible: modelData !== "" && hovered && !down
                PC3.ToolTip.delay: Kirigami.Units.toolTipDelay

                background: Rectangle {
                    radius: height / 2
                    color: one.checked ? NgLook.pillOn : one.hovered ? NgLook.hover : "transparent"
                    border.width: one.visualFocus ? Math.max(1, NgLook.px(1.5)) : one.checked ? 1 : 0
                    border.color: one.visualFocus ? NgLook.chosenEdge : NgLook.chosenRim
                }
                contentItem: Item {
                    NgLabel {
                        id: word
                        anchors.centerIn: parent
                        visible: one.modelData === ""
                        text: one.text
                        color: one.checked ? NgLook.ink : NgLook.soft
                        font.pixelSize: NgLook.px(12)
                    }
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        visible: one.modelData !== ""
                        width: NgLook.px(14)
                        height: width
                        source: one.modelData === "" ? "" : Qt.resolvedUrl("kind-" + one.modelData + ".svg")
                        isMask: true
                        color: one.checked ? NgLook.ink : NgLook.soft
                        roundToIconSize: false
                    }
                    Rectangle {
                        visible: one.fresh
                        x: parent.width - width - NgLook.px(3)
                        y: NgLook.px(2)
                        width: NgLook.px(6)
                        height: width
                        radius: width / 2
                        color: NgLook.accent
                    }
                }
            }
        }
    }
}
