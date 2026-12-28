/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The first line over the list: messages, mail, files, and a button for the other categories. Only what is there; several can be on.

import QtQuick
import QtQuick.Layouts
import plasma.applet.org.morzilla.ngnotify

RowLayout {
    id: kinds

    required property NgSift sift
    // those there are, in their order, and those with something new
    property var there: []
    property var news: ({})
    readonly property var names: NgLook.dict(NgHistory.categories.map(kind => [kind.id, kind]))
    readonly property var first: there.filter(kind => ["messages", "mail", "files"].includes(kind))
    readonly property var others: there.filter(kind => !first.includes(kind))
    readonly property var chosen: others.filter(kind => kind in sift.kinds)
    property bool open: false
    signal more(Item button)

    spacing: NgLook.px(6)
    Accessible.role: Accessible.Grouping
    Accessible.name: NgHistory.t("What is in the list", "Che cosa c’è nell’elenco")

    Repeater {
        model: ["messages", "mail", "files"]
        delegate: NgChip {
            required property string modelData
            visible: kinds.first.includes(modelData)
            text: kinds.names[modelData]?.name ?? ""
            sign: "kind-" + modelData
            tint: NgLook.kindColor(modelData)
            news: !!kinds.news[modelData]
            on: modelData in kinds.sift.kinds
            onClicked: kinds.sift.flip(modelData)
        }
    }
    Item {
        Layout.fillWidth: true
        implicitHeight: 1
    }
    NgChip {
        visible: kinds.others.length > 0
        // (with one of them on, its sign says which)
        sign: kinds.chosen.length === 1 ? "kind-" + kinds.chosen[0] : ""
        tint: kinds.chosen.length === 1 ? NgLook.kindColor(kinds.chosen[0]) : NgLook.accent
        text: NgHistory.t("More", "Altro")
        Accessible.name: [text, kinds.chosen.map(kind => kinds.names[kind].longName).join(", "), news ? NgHistory.t("something new", "qualcosa di nuovo") : ""].filter(Boolean).join(", ")
        news: kinds.others.some(kind => kinds.news[kind])
        on: kinds.open || kinds.chosen.length > 0
        drops: true
        onClicked: kinds.more(this)
    }
}
