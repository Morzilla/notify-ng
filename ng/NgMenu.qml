/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The menus of the column, in the column itself (a window of its own would take the keyboard, and be wider than the column): the other
// categories, the days, the programs, when to remind him, all that can be done with an entry, and the question before a text is kept.

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import plasma.applet.org.morzilla.ngnotify

FocusScope {
    id: menu

    required property Item page
    readonly property NgSift sift: page.sift

    // "", "more", "days", "programs", "later", "entry", "when", "ask"
    property string what
    property var entry: page.nothing
    // the button it belongs to
    property Item from: null
    // what is unfolded: "later", "move", "programs"
    property string sub
    property bool onlyKind: false
    // what waits for his answer
    property var asked: null
    property Item before: null
    property bool keyed: false
    // where it opens, in this item: beside this
    property rect spot
    property bool aside: false

    readonly property bool shown: what.length > 0
    // the days, the programs... are looked up when it opens
    property var lines: []

    visible: shown
    enabled: shown

    // @p at: the place of the pointer, else it opens at @p opener. @p beside: this must not be covered
    function open(which: string, one, opener: Item, at, beside: Item) {
        if (shown && from === opener && what === which) {
            close();
            return;
        }
        if (!shown) {
            before = page.focused;
            keyed = !at && page.byKeys;
        }
        entry = one ?? page.nothing;
        from = opener;
        sub = "";
        onlyKind = false;
        const item = beside ?? opener;
        const place = at ? Qt.point(at.x, at.y) : item.mapToItem(menu, 0, 0);
        spot = at ? Qt.rect(place.x, place.y, 0, 0) : Qt.rect(place.x, place.y, item.width, item.height);
        aside = !!beside;
        flick.contentY = 0;
        what = which;
        make();
        enter();
    }
    // another card in the same place
    function turn(which: string) {
        sub = "";
        what = which;
        flick.contentY = 0;
        make();
        if (which === "when") {
            when.begin();
        }
        enter();
    }
    function enter() {
        if (what === "ask") {
            yes.forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
        } else if (what === "when" && keyed) {
            when.enter();
        } else {
            (keyed ? stops()[0] : null ?? card).forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
        }
    }
    function close() {
        if (!shown) {
            return;
        }
        const one = entry, back = before, how = keyed ? Qt.TabFocusReason : Qt.OtherFocusReason;
        what = "";
        from = null;
        before = null;
        asked = null;
        lines = [];
        if (back && back.visible && back.enabled) {
            back.forceActiveFocus(how);
        } else {
            page.focusOn(one.key, how);
        }
    }

    // --- its lines

    function brief(name: string): string {
        return name.length > 18 ? name.slice(0, 17).trim() + "…" : name;
    }
    function moments(inner: bool): var {
        const names = { hour: t("In 1 hour", "Tra 1 ora"), evening: t("This evening", "Stasera"), morning: t("Tomorrow morning", "Domani mattina"), today: t("This morning", "Stamattina") };
        const list = NgHistory.moments().map(one => ({ id: "at", at: one.at, text: names[one.id], tail: NgHistory.clock(one.at), inner: inner }));
        list.push({ id: "when", text: t("Choose when…", "Scegli quando…"), inner: inner });
        if (entry.later) {
            list.push({ id: "now", text: t("Put it back now", "Rimettila al suo posto"), inner: inner, rule: !inner });
        }
        return list;
    }
    function programs(inner: bool): var {
        const list = page.programs.map(one => ({ id: "program", program: one.program, name: one.name, text: one.name, icon: one.icon, inner: inner, mark: sift.program === one.program ? "check" : "" }));
        if (sift.program) {
            list.push({ id: "program", program: "", name: "", text: t("All the programs", "Tutti i programmi"), inner: inner });
        }
        return list;
    }
    function t(english: string, italian: string): string {
        return NgHistory.t(english, italian);
    }
    function make() {
        const list = [];
        if (what === "more") {
            for (const kind of page.kinds.filter(kind => !["messages", "mail", "files"].includes(kind))) {
                list.push({ id: "kind", kind: kind, text: page.kindName(kind), sign: "kind-" + kind, tint: NgLook.kindColor(kind), tail: page.news[kind] ? t("new", "nuove") : "", box: kind in sift.kinds });
            }
            if (page.programs.length > 1 || sift.program) {
                list.push({ id: "fold", sub: "programs", text: t("One program only", "Un solo programma"), mark: sub === "programs" ? "up" : "down", rule: true });
                if (sub === "programs") {
                    list.push(...programs(true));
                }
            }
        } else if (what === "programs") {
            list.push(...programs(false));
        } else if (what === "days") {
            for (const day of page.days) {
                list.push({ id: "day", day: day.day, text: day.name });
            }
        } else if (what === "later") {
            list.push(...moments(false));
        } else if (what === "entry") {
            const name = brief(entry.programName || ""), its = entry.program;
            if (page.textOf(entry)) {
                list.push({ id: "copy", text: t("Copy the text", "Copia testo"), sign: "sign-copy", tail: "C" });
            }
            if (page.canKeep(entry)) {
                list.push({ id: "fold", sub: "later", text: t("Remind me", "Ricordamelo"), sign: "sign-later", mark: sub === "later" ? "up" : "down" });
                if (sub === "later") {
                    list.push(...moments(true));
                }
                list.push({ id: "pin", text: entry.pinned ? t("Do not pin it any more", "Non fissare più") : t("Pin to the top", "Fissa in alto"), sign: "sign-pin", tail: "P" });
            }
            const begun = list.length > 0;
            if (its && NgHistory.there) {
                list.push(NgHistory.isSilenced(its) ? { id: "sound", text: t("End the silence of %1", "Riattiva %1").arg(name), sign: "sign-mute", rule: begun }
                    : { id: "mute", text: t("Silence %1 for 1 hour", "Silenzia %1 per 1 ora").arg(name), sign: "sign-mute", rule: begun });
                list.push({ id: "fold", sub: "move", text: t("Move %1 to…", "Sposta %1 in…").arg(name), sign: "sign-move", mark: sub === "move" ? "up" : "down" });
                if (sub === "move") {
                    if (entry.kindKey) {
                        list.push({ id: "only", text: t("Only this kind of notice", "Solo gli avvisi di questo tipo"), box: onlyKind, inner: true });
                    }
                    for (const kind of NgHistory.categories.filter(kind => kind.id !== "web" || page.kinds.includes("web"))) {
                        list.push({ id: "move", kind: kind.id, text: kind.longName, sign: "kind-" + kind.id, tint: NgLook.kindColor(kind.id), inner: true, mark: entry.category === kind.id ? "check" : "" });
                    }
                    if (its + (onlyKind ? "|" + entry.kindKey : "") in NgHistory.corrections) {
                        list.push({ id: "move", kind: "", text: t("As it was", "Com’era all’inizio"), inner: true });
                    }
                }
            }
            if (page.canRemove(entry)) {
                list.push({ id: "remove", text: entry.watch && entry.live ? t("Ignore until it is solved", "Ignora finché non si risolve") : t("Remove", "Togli"), sign: "sign-clear", tail: t("Del", "Canc"), rule: list.length > 0 });
            }
        }
        lines = list;
    }
    function run(line, item: Item) {
        const one = entry;
        switch (line.id) {
        case "kind":
            sift.flip(line.kind);
            again(item);
            break;
        case "program":
            close();
            sift.program = line.program;
            sift.programName = line.name;
            sift.turned();
            break;
        case "fold":
            sub = sub === line.sub ? "" : line.sub;
            again(item);
            break;
        case "only":
            onlyKind = !onlyKind;
            again(item);
            break;
        case "day":
            close();
            page.goTo(line.day);
            break;
        case "when":
            turn("when");
            break;
        case "at":
            page.putOff(one, line.at);
            break;
        case "now":
            close();
            page.putOff(one, 0);
            break;
        case "copy":
            close();
            page.copyText(one);
            break;
        case "pin":
            page.pin(one, !one.pinned);
            break;
        case "mute":
            close();
            page.silence(one);
            break;
        case "sound":
            close();
            NgHistory.unsilence(one.program);
            break;
        case "move":
            const kind = onlyKind ? one.kindKey : "";
            close();
            page.move(one, kind, line.kind);
            break;
        case "remove":
            close();
            page.takeAway(one);
            break;
        }
    }
    // the lines are others: the keyboard stays where it was
    function again(item: Item) {
        const key = JSON.stringify([item.what.id, item.what.sub, item.what.kind]), focus = item.visualFocus;
        const how = focus ? Qt.TabFocusReason : Qt.OtherFocusReason;
        card.forceActiveFocus(Qt.OtherFocusReason);
        make();
        (stops().find(one => JSON.stringify([one.what.id, one.what.sub, one.what.kind]) === key) ?? card).forceActiveFocus(how);
    }
    // the question that comes before a text of his is written on the disk
    function ask(one, then) {
        asked = then;
        entry = one;
        if (shown) {
            turn("ask");
        }
        return shown;
    }
    function answer(keeps: string) {
        const then = asked;
        NgHistory.setRule("keepChosen", keeps);
        close();
        then?.();
    }
    function stops(): var {
        return Array.from({ length: rows.count }, (_, i) => rows.itemAt(i)).filter(Boolean);
    }
    function go(by: int) {
        const list = stops(), at = list.findIndex(item => item.activeFocus);
        const next = list[at < 0 ? (by > 0 ? 0 : list.length - 1) : (at + by + list.length) % list.length];
        next?.forceActiveFocus(Qt.TabFocusReason);
        if (next) {
            const top = next.mapToItem(inside, 0, 0).y;
            flick.contentY = Math.max(0, Math.min(Math.max(flick.contentY, top + next.height - flick.height + NgLook.px(6)), top));
        }
    }
    Keys.onPressed: event => {
        const lined = lines.length > 0;
        if (event.key === Qt.Key_Escape) {
            close();
        } else if (lined && (event.key === Qt.Key_Down || event.key === Qt.Key_Up)) {
            go(event.key === Qt.Key_Down ? 1 : -1);
        } else if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
            // (nothing of the list is meant)
            event.accepted = true;
            return;
        } else if (lined) {
            go(event.key === Qt.Key_Tab ? 1 : -1);
        } else {
            return;
        }
        event.accepted = true;
    }

    // Everything else waits. (Above the list as well: the heading)
    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -NgLook.px(80)
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onPressed: menu.close()
        onWheel: wheel => wheel.accepted = true
        HoverHandler {
            blocking: true
        }
    }
    RectangularShadow {
        anchors.fill: card
        radius: card.radius
        offset.y: NgLook.px(10)
        blur: NgLook.px(30)
        color: NgLook.shade
    }
    Rectangle {
        id: card

        readonly property real edge: NgLook.px(12)
        readonly property real full: inside.implicitHeight + 2 * NgLook.px(6)
        width: Math.min(menu.width - 2 * edge, NgLook.px(menu.what === "more" ? 286 : menu.what === "days" ? 216 : menu.what === "later" ? 234 : menu.what === "when" ? 250 : menu.what === "ask" ? 300 : 266))
        height: Math.min(full, menu.height - 2 * edge)
        x: Math.max(edge, Math.min(menu.width - width - edge, menu.spot.width > 0 && menu.what !== "days" ? menu.spot.x + menu.spot.width - width : menu.spot.x))
        y: {
            const gap = menu.spot.height > 0 ? NgLook.px(4) : 0, last = menu.height - height - NgLook.px(8);
            const below = menu.spot.y + menu.spot.height + gap, above = menu.spot.y - height - gap;
            return below <= last ? below : menu.aside && above >= 0 ? above : Math.max(0, last);
        }
        radius: NgLook.px(14)
        border.width: 1
        border.color: NgLook.rim
        gradient: Gradient {
            GradientStop {
                position: 0
                color: NgLook.popFirst
            }
            GradientStop {
                position: 1
                color: NgLook.popSecond
            }
        }
        Accessible.role: menu.what === "ask" || menu.what === "when" ? Accessible.Dialog : Accessible.PopupMenu
        Accessible.name: title.text || NgHistory.t("Commands", "Comandi")
        // (a click between two lines does not close it)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: NgLook.px(6)
            contentHeight: inside.implicitHeight
            contentWidth: width
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: interactive

            ColumnLayout {
                id: inside
                width: flick.width
                spacing: 0
                NgLabel {
                    id: title
                    Layout.fillWidth: true
                    Layout.margins: NgLook.px(10)
                    Layout.topMargin: NgLook.px(5)
                    Layout.bottomMargin: NgLook.px(5)
                    visible: text.length > 0
                    small: true
                    font.weight: Font.DemiBold
                    text: menu.what === "later" || menu.what === "when" ? menu.t("Remind me", "Ricordamelo") : menu.what === "days" ? menu.t("Go to", "Vai a") : menu.what === "programs" ? menu.t("One program only", "Un solo programma")
                        : menu.what === "ask" ? menu.t("Its text on this computer", "Il suo testo su questo computer") : ""
                }
                Repeater {
                    id: rows
                    model: menu.lines.length
                    delegate: NgMenuRow {
                        required property int index
                        Layout.fillWidth: true
                        what: menu.lines[index] ?? ({ text: "" })
                        onClicked: menu.run(what, this)
                    }
                }
                // (what he chose already)
                NgLabel {
                    Layout.fillWidth: true
                    Layout.leftMargin: NgLook.px(10)
                    Layout.rightMargin: NgLook.px(10)
                    Layout.topMargin: NgLook.px(8)
                    Layout.bottomMargin: NgLook.px(5)
                    visible: menu.what === "later" && !!menu.entry.secret && NgHistory.rules.keepChosen === "no" && !NgHistory.rules.keepText
                    small: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    text: menu.t("If Plasma starts again before then, its text is no longer there.", "Se Plasma riparte prima, il testo non c’è più.")
                }
                NgWhen {
                    id: when
                    Layout.fillWidth: true
                    Layout.margins: NgLook.px(8)
                    visible: menu.what === "when"
                    onChosen: moment => menu.page.putOff(menu.entry, moment)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: NgLook.px(10)
                    Layout.topMargin: 0
                    visible: menu.what === "ask"
                    spacing: NgLook.px(10)
                    NgLabel {
                        id: reason
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 12
                        text: menu.t("To find it again after a restart I keep the text of this message on the computer, until you remove it. I do the same with the others you choose, never with login codes.",
                                     "Per ritrovarlo dopo un riavvio salvo il testo di questo messaggio sul computer, finché non lo togli. Faccio lo stesso con gli altri che scegli, mai con i codici di accesso.")
                    }
                    NgLabel {
                        Layout.fillWidth: true
                        small: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        text: menu.t("You can change it under “What is kept”.", "Puoi cambiare idea in “Che cosa resta”.")
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: NgLook.px(8)
                        NgButton {
                            id: yes
                            strong: true
                            text: menu.t("All right", "Va bene")
                            // (what is asked is read with it)
                            Accessible.description: reason.text
                            onClicked: menu.answer("yes")
                        }
                        NgButton {
                            text: menu.t("Without the text", "Senza testo")
                            onClicked: menu.answer("no")
                        }
                    }
                }
            }
        }
    }
}
