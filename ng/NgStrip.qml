/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What is over the list: the categories, and under them the mark of what he is reading (a click on it goes to a day) with the other filters.

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

ColumnLayout {
    id: strip

    required property Item page
    readonly property NgSift sift: page.sift
    // nothing of the second line is cut: first the note goes, then the words of what is short of room
    readonly property real room: width - NgLook.px(4)
    readonly property real must: (where.visible ? where.implicitWidth : programs.implicitWidth) + (todo.visible ? todo.implicitWidth + line.spacing : 0) + (all.visible ? all.implicitWidth + line.spacing : 0)

    spacing: NgLook.px(7)

    NgKinds {
        Layout.fillWidth: true
        visible: strip.page.kinds.length > 1
        sift: strip.sift
        there: strip.page.kinds
        news: strip.page.news
        open: strip.page.menuOpen && strip.page.menuFrom?.drops === true && strip.page.menuWhat === "more"
        onMore: button => strip.page.openMenu("more", null, button)
    }
    RowLayout {
        id: line
        Layout.fillWidth: true
        spacing: NgLook.px(6)

        T.AbstractButton {
            id: where
            visible: !strip.sift.seeking && strip.page.reading.length > 0
            implicitWidth: Math.ceil(mark.implicitWidth) + NgLook.px(goes ? 32 : 13)
            implicitHeight: NgLook.px(26)
            readonly property bool goes: strip.page.days.length > 1
            enabled: goes
            hoverEnabled: true
            focusPolicy: Qt.TabFocus
            Accessible.role: goes ? Accessible.ButtonMenu : Accessible.Heading
            Accessible.name: strip.page.reading
            Accessible.description: goes ? NgHistory.t("Go to a day", "Vai a un giorno") : ""
            Keys.onReturnPressed: click()
            Keys.onEnterPressed: click()
            onClicked: strip.page.openMenu("days", null, where)
            background: Rectangle {
                radius: height / 2
                color: where.hovered && where.goes || strip.page.menuFrom === where ? NgLook.hover : "transparent"
                border.width: where.visualFocus ? Math.max(1, NgLook.px(1.5)) : 0
                border.color: NgLook.chosenEdge
            }
            contentItem: Item {
                NgLabel {
                    id: mark
                    x: NgLook.px(6)
                    anchors.verticalCenter: parent.verticalCenter
                    text: strip.page.reading
                    font.weight: Font.DemiBold
                }
                Kirigami.Icon {
                    visible: where.goes
                    x: mark.x + mark.width + NgLook.px(5)
                    anchors.verticalCenter: parent.verticalCenter
                    width: NgLook.px(12)
                    height: width
                    source: "arrow-down-symbolic"
                    isMask: true
                    color: NgLook.soft
                    roundToIconSize: false
                }
            }
        }
        NgLabel {
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            small: true
            text: strip.page.going ? NgHistory.t("One moment…", "Un momento…") : strip.sift.seeking ? "" : strip.sift.program ? NgHistory.t("only %1", "solo %1").arg(strip.sift.programName) : strip.sift.narrowed || !strip.page.readingNow ? "" : strip.page.note
            // (whole, or not at all)
            opacity: truncated ? 0 : 1
            Accessible.ignored: truncated || text.length === 0
        }
        NgChip {
            id: news
            readonly property string full: NgHistory.t("%1 new", strip.page.unseen === 1 ? "%1 nuova" : "%1 nuove").arg(strip.page.unseen)
            TextMetrics {
                id: fullWords
                font.family: NgLook.family
                font.pixelSize: NgLook.px(12.5)
                text: news.full
            }
            high: 26
            visible: strip.page.unseen > 0 || strip.sift.fresh
            news: true
            newsFirst: true
            text: strip.must + fullWords.advanceWidth + NgLook.px(40) > strip.room ? String(strip.page.unseen) : full
            Accessible.name: full
            hint: text === full ? "" : full
            on: strip.sift.fresh
            onClicked: {
                strip.sift.fresh = !strip.sift.fresh;
                strip.sift.turned();
            }
        }
        NgChip {
            id: todo
            high: 26
            visible: strip.page.anyTodo || strip.sift.todo
            text: NgHistory.t("To do", "Da fare")
            hint: NgHistory.t("What can still be answered, or has a button of its program", "Quelle a cui puoi ancora rispondere, o con un pulsante del programma")
            on: strip.sift.todo
            onClicked: {
                strip.sift.todo = !strip.sift.todo;
                strip.sift.turned();
            }
        }
        NgChip {
            id: programs
            high: 26
            visible: strip.sift.seeking && strip.page.programs.length > 1
            text: strip.sift.programName || NgHistory.t("Program", "Programma")
            drops: true
            on: strip.sift.program.length > 0
            onClicked: strip.page.openMenu("programs", null, programs)
        }
        NgButton {
            id: all
            visible: strip.sift.narrowed && !strip.sift.seeking
            implicitHeight: NgLook.px(26)
            bare: true
            text: NgHistory.t("Show all", "Mostra tutte")
            onClicked: strip.page.showAll()
        }
    }
}
