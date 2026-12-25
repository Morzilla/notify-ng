/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// An entry one can still do something with. `entry` is made by NgColumn (see its show... functions).

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: card

    required property var entry
    required property Item page
    readonly property bool hero: entry.gauge !== undefined
    readonly property real lead: hero || entry.figure ? figure.width : NgLook.px(entry.picture ? 64 : 34)
    // the buttons go under the words when they are wide, or the title would be cut beside them
    readonly property bool narrow: actions.implicitWidth > width * 0.33 || (actions.implicitWidth > 0 && title.implicitWidth + time.implicitWidth + lead + actions.implicitWidth + NgLook.px(66) > width)
    // the keyboard is in it (a card without a button is reached with Tab itself)
    readonly property bool holding: page.holds(card)
    readonly property alias over: hover.hovered
    readonly property alias replying: field.typing
    // no line of it is cut
    property bool whole: false

    implicitHeight: Math.max(NgLook.px(56), layout.implicitHeight + NgLook.px(hero ? 26 : 18))
    radius: NgLook.px(hero ? 22 : 19)
    border.width: activeFocus ? Math.max(1, NgLook.px(1.5)) : 1
    border.color: activeFocus ? NgLook.chosenEdge : NgLook.rim
    activeFocusOnTab: entry.buttons.length === 0 && !entry.reply
    Keys.onPressed: event => {
        if (!field.typing) {
            page.pressed(event, entry, card);
        }
    }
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
    Accessible.role: Accessible.ListItem
    Accessible.name: [entry.wrong && !entry.figure ? NgHistory.t("Error", "Errore") : "", entry.figure ? entry.figure + (entry.unit === "%" || !entry.unit ? entry.unit ?? "" : " " + entry.unit) : "", entry.title, entry.sub, entry.at ? NgHistory.spoken(entry.at) : "", page.kindName(entry.group)].filter(Boolean).join(", ")

    HoverHandler {
        id: hover
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: card.page.menuFor(card.entry, card)
    }

    ColumnLayout {
        id: layout
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: NgLook.px(card.entry.picture ? 8 : 16)
            rightMargin: NgLook.px(10)
        }
        spacing: NgLook.px(9)

        RowLayout {
            spacing: NgLook.px(12)

            NgFigure {
                id: figure
                Accessible.ignored: true
                Layout.preferredWidth: card.hero ? -1 : Math.max(implicitWidth, NgLook.px(54))
                visible: !!card.entry.figure
                value: card.entry.figure ?? ""
                unit: card.entry.unit ?? ""
                size: card.hero ? 44 : 26
                tint: card.entry.wrong ? NgLook.amber : card.entry.running ? NgLook.accent : NgLook.ink
            }
            // who wrote, or the program
            NgFace {
                visible: !card.entry.figure && !card.entry.picture && !card.entry.wrong
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: NgLook.px(2)
                entry: card.entry
            }
            Kirigami.Icon {
                visible: !!card.entry.wrong && !card.entry.figure
                Layout.alignment: Qt.AlignTop
                Layout.margins: NgLook.px(5)
                implicitWidth: NgLook.px(24)
                implicitHeight: NgLook.px(24)
                source: "dialog-error-symbolic"
                isMask: true
                color: NgLook.amber
                roundToIconSize: false
            }
            NgPicture {
                visible: !!card.entry.picture
                url: card.entry.picture ?? ""
                direct: !!card.entry.direct
                video: !!card.entry.video
                Layout.preferredWidth: NgLook.px(64)
                Layout.preferredHeight: NgLook.px(card.narrow ? 60 : 42)
            }
            ColumnLayout {
                spacing: NgLook.px(1)
                Layout.fillWidth: true
                RowLayout {
                    spacing: NgLook.px(8)
                    NgLabel {
                        id: title
                        Layout.fillWidth: true
                        text: card.entry.title
                        wrapMode: Text.Wrap
                        maximumLineCount: card.whole ? 20 : 3
                        font.weight: Font.DemiBold
                        font.pixelSize: NgLook.px(card.hero ? 14 : 13)
                    }
                    // (one place for both: with the pointer on it nothing wraps anew)
                    Item {
                        Layout.alignment: Qt.AlignTop
                        implicitWidth: Math.max(time.implicitWidth, away.implicitWidth)
                        implicitHeight: Math.max(time.implicitHeight, away.implicitHeight)
                        NgLabel {
                            id: time
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            small: true
                            visible: !away.visible && text.length > 0
                            text: card.entry.time ?? ""
                        }
                        T.AbstractButton {
                            id: away
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: (card.over || card.holding) && !(card.entry.rows ?? []).some(row => row.isRunning)
                            focusPolicy: Qt.TabFocus
                            implicitWidth: NgLook.px(20)
                            implicitHeight: NgLook.px(18)
                            text: card.entry.open ? NgHistory.t("Ignore", "Ignora") : NgHistory.t("Remove", "Togli")
                            Accessible.name: text
                            onClicked: card.page.takeAway(card.entry)
                            contentItem: Kirigami.Icon {
                                source: "window-close-symbolic"
                                isMask: true
                                color: away.hovered || away.visualFocus ? NgLook.ink : NgLook.soft
                            }
                    }
                    }
                }
                NgLabel {
                    id: words
                    Layout.fillWidth: true
                    small: !card.entry.message
                    visible: text.length > 0
                    text: card.entry.sub ?? ""
                    wrapMode: Text.Wrap
                    // (of a job it is the file it is at: another every moment)
                    maximumLineCount: card.entry.running ? 2 : card.whole ? 60 : 8
                }
                NgButton {
                    visible: !card.entry.running && (words.truncated || title.truncated || card.whole)
                    bare: true
                    Layout.leftMargin: -NgLook.px(8)
                    text: card.whole ? NgHistory.t("Less", "Meno") : NgHistory.t("The whole text", "Tutto il testo")
                    onClicked: {
                        card.page.keepStill(card);
                        card.whole = !card.whole;
                    }
                }
                // (what does not fit beside the words goes under them)
                Flow {
                    id: below
                    Layout.fillWidth: true
                    Layout.topMargin: NgLook.px(5)
                    visible: card.narrow && !card.hero && under.count > 0
                    spacing: NgLook.px(8)
                    Repeater {
                        id: under
                        model: card.narrow && !card.hero ? card.entry.buttons.length : 0
                        delegate: NgAction {
                            owner: card
                            most: below.width
                        }
                    }
                }
            }
            Row {
                id: actions
                visible: !card.narrow && !card.hero && card.entry.buttons.length > 0
                spacing: NgLook.px(6)
                Repeater {
                    model: card.hero ? 0 : card.entry.buttons.length
                    delegate: NgAction {
                        owner: card
                    }
                }
            }
        }
        NgGauge {
            visible: card.hero || card.entry.progress !== undefined
            Layout.fillWidth: true
            Layout.rightMargin: NgLook.px(6)
            Layout.topMargin: card.hero ? NgLook.px(2) : -NgLook.px(3)
            now: card.entry.gauge?.now ?? card.entry.progress ?? 0
            peak: card.entry.gauge?.peak ?? 0
            mark: card.entry.gauge?.mark ?? 0
            wrong: !!card.entry.wrong
        }
        Flow {
            id: foot
            Layout.fillWidth: true
            visible: card.hero && card.entry.buttons.length > 0
            Layout.topMargin: NgLook.px(3)
            spacing: NgLook.px(8)
            Repeater {
                model: card.hero ? card.entry.buttons.length : 0
                delegate: NgAction {
                    owner: card
                    most: foot.width
                }
            }
        }
        NgReply {
            id: field
            visible: !!card.entry.reply
            Layout.fillWidth: true
            owner: card
        }
    }
}
