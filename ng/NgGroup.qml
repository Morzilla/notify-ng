/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// One of the groups. Closed it is a card with what matters in it (the figures, the last message, the last files);
// open, what one can act on comes first, then the memories, a few at a time.

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Column {
    id: group

    required property Item page
    required property string name
    required property string title
    property string note
    property string brief
    property string others
    property bool opened: false
    // what the closed card shows at its end: [{symbol, value, unit, wrong}] and pictures
    property var figures: []
    property var pictures: []
    property var last: null
    // (more where there is room, see NgColumn.fill)
    property int extra: 0
    readonly property int base: page.pastBase + extra
    property int pastShown: base
    property int pastCount: 0

    visible: cards.count + lines.count > 0
    spacing: NgLook.px(4)

    // The same delegates stay for the same entries: a reply half written is not lost when another thing changes
    function sync(list, wanted) {
        for (let i = list.count - 1; i >= 0; --i) {
            if (!wanted.includes(list.get(i).key)) {
                list.remove(i);
            }
        }
        for (let i = 0; i < wanted.length; ++i) {
            if (i < list.count && list.get(i).key === wanted[i]) {
                continue;
            }
            let from = -1;
            for (let j = i + 1; j < list.count; ++j) {
                if (list.get(j).key === wanted[i]) {
                    from = j;
                    break;
                }
            }
            if (from >= 0) {
                list.move(from, i, 1);
            } else {
                list.insert(i, { key: wanted[i] });
            }
        }
    }
    function take(live, past) {
        pastCount = past.length;
        sync(cards, live);
        sync(lines, past.slice(0, pastShown));
    }

    function stops(): var {
        const list = [head];
        for (const items of opened ? [cardItems, lineItems] : []) {
            for (let i = 0; i < items.count; ++i) {
                list.push(items.itemAt(i));
            }
        }
        if (opened && rest.visible) {
            list.push(rest);
        }
        return list.filter(Boolean);
    }

    ListModel {
        id: cards
    }
    ListModel {
        id: lines
    }

    T.AbstractButton {
        id: head
        width: parent.width
        implicitHeight: NgLook.px(group.opened ? 34 : 58)
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        text: group.title
        Accessible.name: [group.title, group.note || (group.opened ? "" : [group.brief, group.others].filter(Boolean).join(", "))].filter(Boolean).join(", ")
        Accessible.description: group.opened ? NgHistory.t("Open", "Aperto") : NgHistory.t("Closed", "Chiuso")
        onClicked: group.page.toggle(group)
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()

        background: Rectangle {
            radius: NgLook.px(group.opened ? 14 : 20)
            color: group.opened ? (head.hovered ? NgLook.hover : "transparent") : head.hovered ? NgLook.chosen : NgLook.control
            border.width: head.visualFocus ? Math.max(1, NgLook.px(1.5)) : group.opened ? 0 : 1
            border.color: head.visualFocus ? NgLook.chosenEdge : NgLook.rim
        }
        contentItem: Item {
            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: NgLook.px(group.opened ? 6 : 14)
                    rightMargin: NgLook.px(12)
                }
                spacing: NgLook.px(12)
                NgFace {
                    visible: !group.opened && !!group.last
                    entry: group.last ?? ({})
                    size: 36
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    NgLabel {
                        Layout.fillWidth: true
                        text: group.title
                        font.weight: Font.DemiBold
                        font.pixelSize: NgLook.px(14)
                    }
                    RowLayout {
                        visible: !group.opened && said.text.length > 0
                        spacing: NgLook.px(5)
                        NgLabel {
                            id: said
                            Layout.fillWidth: true
                            Layout.maximumWidth: Math.ceil(implicitWidth)
                            small: true
                            text: group.last ? [group.last.title, group.last.sub].filter(Boolean).join(": ") : group.note || group.brief
                        }
                        // (it is not cut with a long title)
                        NgLabel {
                            visible: !group.last && !group.note && text.length > 0
                            small: true
                            text: group.others
                        }
                    }
                }
                NgLabel {
                    visible: group.opened
                    small: true
                    text: group.note
                }
                Repeater {
                    model: group.opened ? 0 : group.pictures.length
                    delegate: NgPicture {
                        required property int index
                        url: group.pictures[index]
                        implicitWidth: NgLook.px(42)
                        implicitHeight: NgLook.px(36)
                    }
                }
                Repeater {
                    model: group.opened ? 0 : group.figures.length
                    delegate: Row {
                        id: sign
                        required property int index
                        readonly property var what: group.figures[index]
                        spacing: NgLook.px(5)
                        Kirigami.Icon {
                            visible: !!sign.what.symbol
                            anchors.verticalCenter: parent.verticalCenter
                            width: NgLook.px(15)
                            height: width
                            source: sign.what.symbol ?? ""
                            isMask: true
                            color: NgLook.soft
                            roundToIconSize: false
                        }
                        NgFigure {
                            anchors.verticalCenter: parent.verticalCenter
                            size: 18
                            value: sign.what.value
                            unit: sign.what.unit ?? ""
                            tint: sign.what.wrong ? NgLook.amber : sign.what.running ? NgLook.accent : NgLook.ink
                        }
                    }
                }
                NgLabel {
                    visible: !group.opened && !!group.last
                    small: true
                    text: group.last?.time ?? ""
                }
                Kirigami.Icon {
                    implicitWidth: NgLook.px(14)
                    implicitHeight: NgLook.px(14)
                    source: "arrow-down-symbolic"
                    rotation: group.opened ? 180 : 0
                    isMask: true
                    color: NgLook.soft
                    roundToIconSize: false
                }
            }
        }
    }

    Column {
        width: parent.width
        visible: group.opened
        spacing: NgLook.px(8)
        Repeater {
            id: cardItems
            // (also when closed: a reply half written stays)
            model: cards
            delegate: NgCard {
                required property string key
                width: group.width
                page: group.page
                entry: group.page.byKey[key] ?? group.page.nothing
            }
        }
    }
    Column {
        width: parent.width
        visible: group.opened
        Repeater {
            id: lineItems
            model: group.opened ? lines : null
            delegate: NgLine {
                required property string key
                width: group.width
                page: group.page
                entry: group.page.byKey[key] ?? group.page.nothing
            }
        }
        NgButton {
            id: rest
            visible: group.pastCount > lines.count || group.pastShown > group.base
            bare: true
            text: group.pastCount > lines.count ? NgHistory.t("%1 more", group.pastCount - lines.count === 1 ? "Un’altra" : "Altre %1").replace("%1", group.pastCount - lines.count) : NgHistory.t("Show fewer", "Mostra meno")
            onClicked: {
                group.pastShown = group.pastCount > lines.count ? group.pastShown + 20 : Qt.binding(() => group.base);
                group.page.rebuild();
            }
        }
    }
}
