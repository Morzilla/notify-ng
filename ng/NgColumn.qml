/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The history as a column: at the top what goes on now and what waits for him, then conversations, system, files. What Plasma has now (NgRows) and what ng-notifyd keeps
// (NgHistory) are one list here: an entry known to both is shown once, with the buttons of the notification while it lives.

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.extras as PlasmaExtras
import plasma.applet.org.morzilla.ngnotify

FocusScope {
    id: page

    required property NgRows rows
    required property NotificationManager.Settings settings
    property bool shown: false
    property bool keeping: false

    property var byKey: ({})
    readonly property var nothing: ({ title: "", buttons: [] })
    // how many entries can be cleared
    property int clearable: 0
    property int silent: 0
    // the groups he opened or closed himself, until the list is closed
    property var chosen: ({})
    property var busy: ({})
    property string trouble
    readonly property var groups: [now, chat, system, file]
    readonly property bool empty: groups.every(group => !group.visible)
    // how many memories a group shows at first: more on a high screen
    readonly property int pastBase: Math.max(4, Math.floor((height - NgLook.px(420)) / NgLook.px(60)))
    // (with an empty list the keyboard is here. The page itself would hand it to the button that had it last, also a hidden one)
    Item {
        id: rest
        anchors.fill: parent
        Accessible.role: Accessible.Pane
        Accessible.name: page.empty ? page.t("Notifications, nothing new", "Notifiche, niente di nuovo") : ""
    }
    Component.onCompleted: {
        NgLook.around = page;
        rebuild();
    }
    onShownChanged: {
        if (shown) {
            NgLook.around = page;
            NgHistory.refresh();
            rebuild();
        } else {
            chosen = {};
            keeping = false;
            trouble = "";
            flick.contentY = 0;
            for (const group of groups) {
                group.extra = 0;
                group.pastShown = Qt.binding(() => group.base);
            }
        }
    }
    Timer {
        interval: 5000
        repeat: true
        running: page.shown
        onTriggered: {
            NgHistory.refresh();
            page.rebuild();
        }
    }
    Timer {
        id: soon
        interval: 60
        onTriggered: page.rebuild()
    }
    Connections {
        target: page.rows
        // (closed, nobody sees it: it is made anew when it opens)
        enabled: page.shown
        function onChanged() {
            if (!soon.running) {
                soon.start();
            }
        }
        function onStepped(row) {
            page.step(row);
        }
    }
    Connections {
        target: NgHistory
        function onChanged() {
            if (page.shown && !soon.running) {
                soon.start();
            }
        }
        function onFilesChanged() {
            onChanged();
        }
        function onActed(id, result) {
            page.setBusy(id, false);
            page.trouble = result.startsWith("failed") ? NgHistory.t("It did not work: %1", "Non è riuscito: %1").arg(result.slice(8)) : "";
        }
    }

    function t(english: string, italian: string): string {
        return NgHistory.t(english, italian);
    }
    function setBusy(id: string, on: bool) {
        const all = Object.assign({}, busy);
        all[id] = on;
        busy = all;
        rebuild();
    }
    function toggle(group: NgGroup) {
        const all = Object.assign({}, chosen);
        all[group.name] = !group.opened;
        chosen = all;
        rebuild();
    }

    // --- what an entry shows

    function fileButtons(urls, running: bool): var {
        const there = urls.filter(url => NgHistory.exists(url));
        if (running || there.length !== 1) {
            return [];
        }
        return [{ id: "open", url: there[0], label: t("Open", "Apri"), strong: true }, { id: "show", url: there[0], label: t("In its folder", "Nella cartella") }];
    }

    function sinceWhen(moment: real): string {
        const day = new Date(moment), now = new Date(), yesterday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
        const same = other => day.toDateString() === other.toDateString();
        return t("since %1", same(now) ? "dalle %1" : same(yesterday) ? "da %1" : [8, 11].includes(day.getDate()) ? "dall’%1" : "dal %1").arg(NgHistory.when(moment));
    }

    // something ng-notifyd follows: its value now, not the words of the notification
    function showThing(e): var {
        const open = e.state === "open" || e.state === "eased" || e.state === "unknown";
        const solved = e.state === "solved" || e.state === "untilRestart";
        const entry = {
            id: e.id, group: "system", live: open, open: open, solved: solved, wrong: e.state === "open", count: e.count, at: solved ? e.solvedAt : e.updated,
            time: NgHistory.when(solved ? e.solvedAt : e.updated), buttons: [], rows: []
        };
        const unknown = e.state === "unknown";
        if (e.watch === "inotify") {
            entry.symbol = "view-visible-symbolic";
            if (open) {
                entry.title = t("Programs that watch files", "Programmi che sorvegliano i file");
                entry.figure = unknown ? "?" : String(e.value);
                entry.unit = unknown ? "" : "%";
                entry.sub = unknown ? t("The value cannot be read now.", "Adesso il valore non si legge.")
                    : e.state === "open" ? t("%1 of %2. At 100% some programs no longer see files change.", "%1 su %2. Al 100 % alcuni programmi non vedono più i file che cambiano.").arg(e.used).arg(e.limit)
                    : t("%1 of %2, it was at %3% (%4)", "%1 su %2, era al %3 % (%4)").arg(e.used).arg(e.limit).arg(e.peak).arg(NgHistory.when(e.peakAt));
                entry.gauge = unknown ? undefined : { now: e.value, peak: e.peak, mark: e.mark };
                entry.buttons = [{ id: "raise", label: busy[e.id] ? t("Waiting…", "In attesa…") : t("Raise the limit", "Aumenta il limite"), strong: true, lock: true, busy: !!busy[e.id], hint: t("Asks for the administrator's password", "Chiede la password di amministratore") }];
            } else {
                entry.title = e.state === "untilRestart" ? t("Files watched: solved until the restart", "File sorvegliati: risolto fino al riavvio") : solved ? t("Files watched: limit raised to %1", "File sorvegliati: limite portato a %1").arg(e.limit) : t("Too many programs watched files", "Troppi programmi sorvegliavano i file");
                entry.sub = solved ? t("%1 of %2 in use (%3%).", "Ne sono in uso %1 su %2 (%3 %).").arg(e.used).arg(e.limit).arg(e.value) : t("It reached %1%.", "Era arrivato al %1 %.").arg(e.peak);
                if (e.state === "untilRestart") {
                    entry.buttons = [{ id: "raise", label: t("Raise it for good", "Aumentalo per sempre"), lock: true, busy: !!busy[e.id] }];
                }
            }
        } else if (e.watch === "battery") {
            entry.symbol = e.own ? "battery-low-symbolic" : ({ 5: "input-mouse-symbolic", 6: "input-keyboard-symbolic", 17: "audio-headset-symbolic", 19: "audio-headphones-symbolic", 12: "input-gamepad-symbolic", 8: "phone-symbolic" })[e.kind] ?? "network-bluetooth-symbolic";
            const name = e.own ? t("Battery", "Batteria") : e.name || t("Accessory", "Accessorio");
            entry.title = open ? t("%1 almost empty", "%1 quasi scarica").arg(name) : solved ? (e.charging ? t("%1 charging again", "%1 di nuovo in carica").arg(name) : t("%1 charged", "%1 carica").arg(name)) : t("%1 was almost empty", "%1 era quasi scarica").arg(name);
            if (!e.own) {
                entry.title = open ? t("%1, battery low", "%1, batteria bassa").arg(name) : solved ? t("%1, charging again", "%1, di nuovo in carica").arg(name) : t("%1, battery was low", "%1, batteria bassa").arg(name);
            }
            if (open) {
                entry.figure = String(e.value);
                entry.unit = "%";
                entry.sub = e.own ? t("Connect the charger.", "Collega l’alimentatore.") : sinceWhen(e.begun);
                entry.buttons = e.own ? [{ id: "page", page: "kcm_ngpower", other: "kcm_powerdevilprofilesconfig", label: t("Energy", "Energia") }] : [{ id: "page", page: "kcm_ngbluetooth", other: "kcm_bluetooth", label: "Bluetooth" }];
            } else {
                entry.sub = t("Battery: %1%", "Batteria: %1 %").arg(e.value);
            }
        } else if (e.watch === "disk") {
            const name = e.thing === "system" ? t("System disk", "Disco di sistema") : t("Disk", "Disco");
            entry.symbol = "drive-harddisk-symbolic";
            entry.title = open ? t("%1 almost full", "%1 quasi pieno").arg(name) : solved ? t("%1: there is room again", "%1: c’è di nuovo spazio").arg(name) : t("%1 was almost full", "%1 era quasi pieno").arg(name);
            if (open) {
                entry.figure = NgHistory.bytes(e.free);
                entry.unit = "GB";
                entry.sub = t("free of %1 GB", "liberi su %1 GB").arg(NgHistory.bytes(e.total));
                entry.buttons = [{ id: "page", page: "kcm_ngcontrol", other: "kcm_disks", label: t("Make room", "Fai spazio") }];
            } else {
                entry.sub = t("%1 GB free.", "%1 GB liberi.").arg(NgHistory.bytes(e.free));
            }
        } else if (e.watch === "updates") {
            entry.symbol = "update-none-symbolic";
            entry.title = open ? t("Updates ready", "Aggiornamenti pronti") : t("Updates installed", "Aggiornamenti installati");
            if (open) {
                entry.wrong = false;
                entry.figure = e.value > 0 ? String(e.value) : "";
                entry.icon = "system-software-update";
                entry.sub = t("a restart installs them", "si installano al riavvio");
                entry.buttons = [{ id: "app", app: "org.kde.discover", label: t("See them", "Guarda") }];
            }
        }
        return entry;
    }

    // a notification or a job that Plasma still has
    function showRow(row, stored): var {
        const entry = {
            id: stored?.id ?? "", group: row.group, open: false, live: true, count: stored?.count ?? 1, at: row.when, time: NgHistory.when(row.when), rows: [row],
            icon: row.applicationIconName, app: row.desktopEntry, title: row.summary || row.applicationName || t("File operation", "Operazione sui file"), sub: row.plain, buttons: []
        };
        if (row.isJob) {
            const d = row.jobDetails;
            const running = row.isRunning, paused = row.jobState === NotificationManager.Notifications.JobStateSuspended;
            entry.running = running && !paused;
            entry.open = running;
            entry.sub = running ? (d?.descriptionValue1 || d?.descriptionValue2 || row.applicationName) : row.jobError ? (d?.text || t("It did not finish.", "Non è finito.")) : t("Done", "Finito");
            if (running) {
                const speed = Number(d?.speed ?? 0), left = Number(d?.totalBytes ?? 0) - Number(d?.processedBytes ?? 0);
                const minutes = speed > 0 && left > 0 ? left / speed / 60 : 0;
                if (paused) {
                    entry.sub = t("Paused", "In pausa");
                } else if (minutes > 0) {
                    entry.sub = minutes < 1 ? t("less than a minute left", "manca meno di un minuto") : Math.round(minutes) === 1 ? t("about a minute left", "manca circa un minuto") : t("about %1 minutes left", "mancano circa %1 minuti").arg(Math.round(minutes));
                }
                if (row.percentage > 0) {
                    entry.figure = String(row.percentage);
                    entry.unit = "%";
                }
                entry.progress = row.percentage;
                if (row.suspendable) {
                    entry.buttons.push(paused ? { id: "resume", round: true, symbol: "media-playback-start-symbolic", label: t("Resume", "Riprendi") } : { id: "pause", round: true, symbol: "media-playback-pause-symbolic", label: t("Pause", "Pausa") });
                }
                if (row.killable) {
                    entry.buttons.push({ id: "cancel", round: true, symbol: "window-close-symbolic", label: t("Cancel", "Annulla") });
                }
            } else {
                entry.wrong = row.jobError !== 0;
                entry.buttons = row.jobError ? [] : fileButtons(row.files, false);
            }
            return entry;
        }
        entry.message = row.group === "chat";
        // (a picture of who writes, not the program's own icon again)
        entry.face = row.image && row.group === "chat" ? row.image : "";
        const picture = row.files.find(url => NgHistory.isPicture(url) && NgHistory.exists(url)) ?? (row.files.length === 1 && NgHistory.exists(row.files[0]) ? row.files[0] : undefined);
        entry.picture = picture;
        const buttons = [];
        for (let i = 0; i < row.actionNames.length; ++i) {
            buttons.push({ id: "invoke", name: row.actionNames[i], label: row.actionLabels[i] });
        }
        if (row.hasDefaultAction && !row.actionLabels.includes(row.defaultActionLabel)) {
            buttons.unshift({ id: "invoke", name: "default", label: row.defaultActionLabel || t("View", "Vedi") });
        }
        entry.buttons = (buttons.length > 0 ? buttons : fileButtons(row.files, false)).slice(0, 3);
        if (row.files.length > 0 && !row.files.some(url => NgHistory.exists(url))) {
            entry.sub = t("The file is no longer there.", "Il file non c’è più.");
            entry.buttons = [];
        }
        entry.reply = row.hasReplyAction ? row.replyPlaceholderText || t("Reply to %1", "Rispondi a %1").arg(row.summary) : "";
        // (words alone are a line, whatever Plasma still thinks of them)
        entry.live = entry.buttons.length > 0 || entry.reply.length > 0 || !!entry.picture || row.isPressing;
        entry.open = entry.wrong = row.isPressing;
        return entry;
    }

    function showPast(e): var {
        const urls = (e.urls ?? []).filter(url => NgHistory.exists(url));
        const entry = {
            id: e.id, group: e.group, live: false, open: false, count: e.count, at: e.updated, time: NgHistory.when(e.updated), rows: [], icon: e.icon,
            wrong: !!e.failed, title: e.title || (e.group === "chat" ? t("Message on %1", "Messaggio su %1").arg(e.appName || "") : e.appName || t("Notification", "Notifica")), sub: e.text ?? "", buttons: []
        };
        if (e.group === "file") {
            entry.buttons = e.failed ? [] : fileButtons(urls, false);
            if (!e.failed && (e.urls ?? []).length > 0 && urls.length === 0) {
                entry.sub = t("The file is no longer there.", "Il file non c’è più.");
            }
        } else if (e.app && NgHistory.hasProgram(e.app)) {
            entry.buttons = [{ id: "app", app: e.app, label: t("Open %1", "Apri %1").arg(e.appName || "") }];
        }
        return entry;
    }

    function rebuild() {
        const live = new Map();
        let hushed = 0;
        for (let i = 0; i < rows.count; ++i) {
            const row = rows.at(i);
            // (how many came during "do not disturb": here they are themselves)
            if (row && (row.isJob || row.summary.length > 0) && !(row.isTransient && row.notifyRcName === "libnotificationmanager")) {
                live.set(row.key, row);
                hushed += row.isHushed ? 1 : 0;
            }
        }
        const all = [];
        for (const e of NgHistory.entries) {
            const mine = (e.keys ?? []).map(key => live.get(key)).filter(Boolean);
            for (const row of mine) {
                live.delete(row.key);
            }
            if (e.state === "ignored" || e.state === "hushed") {
                continue;
            }
            // (a memory is written out only when it is shown, below: there can be hundreds)
            const entry = e.watch ? showThing(e) : mine.length > 0 ? showRow(mine[mine.length - 1], e) : { group: e.group, open: false, live: false, at: e.updated, past: e };
            entry.rows = mine;
            entry.key = e.id;
            all.push(entry);
        }
        for (const row of live.values()) {
            const entry = showRow(row, null);
            entry.key = "r:" + row.key;
            all.push(entry);
        }
        all.sort((a, b) => (b.open - a.open) || ((b.wrong ? 1 : 0) - (a.wrong ? 1 : 0)) || b.at - a.at);

        const known = {};
        const lists = groups.map(group => {
            // (what is still open is at the top, whatever it is of)
            const mine = all.filter(entry => entry.open ? group === now : entry.group === group.name);
            const past = mine.filter(entry => !entry.live).sort((a, b) => b.at - a.at);
            for (let i = 0; i < past.length && i < group.pastShown; ++i) {
                if (past[i].past) {
                    past[i] = Object.assign(showPast(past[i].past), { key: past[i].key });
                }
            }
            const acts = mine.filter(entry => entry.live);
            for (const entry of acts.concat(past.slice(0, group.pastShown))) {
                known[entry.key] = entry;
            }
            return { group: group, mine: mine, acts: acts, past: past };
        });
        byKey = known;

        for (const { group, mine, acts, past } of lists) {
            const waiting = mine.filter(entry => entry.open);
            group.take(acts.map(entry => entry.key), past.map(entry => entry.key));
            // what waits for him is never hidden in a closed group, unless he closes it; and what is alone has nothing to make room for
            group.opened = chosen[group.name] ?? (waiting.length > 0 || acts.length > 0 || all.length <= Math.max(6, pastBase * 1.5) || mine.length === all.length);
            group.figures = figuresOf(acts);
            group.pictures = group.name === "file" ? acts.filter(entry => entry.picture).slice(0, 2).map(entry => entry.picture) : [];
            const latest = acts[0] ?? past[0] ?? null;
            group.last = group.name === "chat" ? latest : null;
            // (what a closed group says when nothing in it is new)
            group.brief = latest?.title ?? "";
            group.others = mine.length < 2 ? "" : mine.length === 2 ? t("and one more", group === file ? "e un altro" : "e un’altra")
                : t("and %1 more", group === file ? "e altri %1" : "e altre %1").arg(mine.length - 1);
            if (group === now) {
                const going = waiting.filter(entry => entry.rows.some(row => row.isRunning)).length, look = waiting.length - going;
                group.note = [look > 0 ? t("%1 to look at", "%1 da vedere").arg(look) : "", going === 1 ? t("an operation in progress", "un’operazione in corso") : going > 1 ? t("%1 operations in progress", "%1 operazioni in corso").arg(going) : ""].filter(Boolean).join(", ");
            } else if (group === system) {
                const solved = mine.filter(entry => entry.solved).length;
                group.note = solved > 0 ? t("%1 solved", solved === 1 ? "%1 risolto" : "%1 risolti").arg(solved) : "";
            } else {
                group.note = acts.length > 0 ? fresh(acts.length) : "";
            }
        }
        // (the same measure as NgRows.clear)
        clearable = all.filter(entry => !entry.open && (entry.rows.length === 0 || entry.solved || entry.rows.some(row => row.isOver))).length;
        silent = hushed;
    }
    function fresh(count: int): string {
        return t("%1 new", count === 1 ? "%1 nuovo" : "%1 nuovi").arg(count);
    }
    function figuresOf(acts): var {
        return acts.filter(entry => entry.figure).slice(0, 3).map(entry => ({ symbol: entry.symbol, value: entry.figure, unit: entry.unit, wrong: entry.wrong, running: entry.running }));
    }
    // a job went on: its card alone, many times a second
    function step(row) {
        const key = "r:" + row.key;
        if (key in byKey) {
            byKey = Object.assign({}, byKey, { [key]: Object.assign(showRow(row, null), { key: key }) });
            now.figures = figuresOf(Object.values(byKey).filter(entry => entry.open));
        }
    }

    // --- the keyboard

    readonly property Item focused: Window.activeFocusItem
    // the keyboard is in it
    function holds(item: Item): bool {
        for (let one = focused; one; one = one.parent) {
            if (one === item) {
                return true;
            }
        }
        return false;
    }
    // where the arrows stop: the heads of the groups, the cards, the lines
    function stops(): var {
        return groups.filter(group => group.visible).reduce((list, group) => list.concat(group.stops()), []);
    }
    function go(by: int): bool {
        const list = stops(), at = list.findIndex(item => holds(item));
        const next = keeping ? null : at >= 0 ? list[at + by] : by > 0 ? list[0] : holds(foot) ? list[list.length - 1] : null;
        next?.forceActiveFocus(Qt.TabFocusReason);
        return !!next;
    }
    // @p keyed: he came with the keyboard, and sees where it is
    function enter(keyed: bool) {
        (stops()[0] ?? rest).forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
    }
    // Where there is room, a group shows more than the usual few
    function fill() {
        const more = Math.floor((flick.height - inside.height) / NgLook.px(34));
        const group = shown && !keeping && more > 1 ? groups.find(group => group.visible && group.opened && group.pastCount > group.pastShown) : undefined;
        if (group) {
            group.extra += Math.min(more, group.pastCount - group.pastShown);
            rebuild();
        }
    }
    Timer {
        id: filling
        interval: 40
        onTriggered: page.fill()
    }
    // what has the keyboard is always in sight
    onFocusedChanged: {
        if (shown && focused && holds(inside)) {
            const top = focused.mapToItem(inside, 0, 0).y - NgLook.px(8), foot = top + focused.height + NgLook.px(16);
            if (top < flick.contentY) {
                flick.contentY = Math.max(0, top);
            } else if (foot > flick.contentY + flick.height) {
                flick.contentY = Math.max(0, Math.min(top, Math.min(foot, flick.contentHeight) - flick.height));
            }
        }
    }
    onKeepingChanged: {
        flick.contentY = 0;
        if (shown) {
            // (what had the keyboard is hidden now)
            Qt.callLater(() => keeping ? keep.enter() : enter(false));
        }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            event.accepted = go(event.key === Qt.Key_Down ? 1 : -1);
        }
    }
    // the keys that a card and a line have in common
    function pressed(event, entry, item: Item) {
        if (event.key === Qt.Key_Delete) {
            takeAway(entry);
        } else if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier)) {
            menuFor(entry, item);
        } else {
            return;
        }
        event.accepted = true;
    }

    // --- what one does with it

    function run(entry, what) {
        switch (what.id) {
        case "raise":
            trouble = "";
            setBusy(entry.id, true);
            NgHistory.act(entry.id, "raise");
            break;
        case "open":
            Qt.openUrlExternally(what.url);
            break;
        case "show":
            NgHistory.showInFolder(what.url);
            break;
        case "app":
            NgHistory.openProgram(what.app);
            break;
        case "page":
            NgHistory.openPage(what.page, what.other);
            break;
        case "invoke":
            rows.invoke(entry.rows[entry.rows.length - 1], what.name);
            break;
        case "pause":
            rows.suspend(entry.rows[0]);
            break;
        case "resume":
            rows.resume(entry.rows[0]);
            break;
        case "cancel":
            rows.kill(entry.rows[0]);
            break;
        }
    }
    function reply(entry, text: string) {
        rows.reply(entry.rows[entry.rows.length - 1], text);
    }
    function takeAway(entry) {
        if (entry.rows.some(row => row.isRunning)) {
            return;
        }
        // (the keyboard goes on from the next one, or the one before)
        const list = stops(), at = list.findIndex(item => item.entry === entry && holds(item));
        if (at >= 0) {
            (list[at + 1]?.entry ? list[at + 1] : list[at - 1]).forceActiveFocus(Qt.TabFocusReason);
        }
        for (const row of entry.rows.slice()) {
            rows.close(row);
        }
        if (entry.id) {
            NgHistory.dismiss(entry.id);
        }
    }
    function menuFor(entry, item: Item) {
        menu.entry = entry;
        menu.visualParent = item;
        menu.openRelative();
    }

    PlasmaExtras.Menu {
        id: menu
        property var entry: page.nothing
        placement: PlasmaExtras.Menu.BottomPosedRightAlignedPopup
        PlasmaExtras.MenuItem {
            text: menu.entry.open && !(menu.entry.rows ?? []).some(row => row.isPressing) ? page.t("Ignore until it is solved", "Ignora finché non si risolve") : page.t("Remove from the list", "Togli dall’elenco")
            icon: "edit-delete-remove"
            visible: !(menu.entry.rows ?? []).some(row => row.isRunning)
            onClicked: page.takeAway(menu.entry)
        }
        PlasmaExtras.MenuItem {
            text: page.t("What is kept…", "Che cosa resta…")
            icon: "view-history"
            onClicked: page.keeping = true
        }
        PlasmaExtras.MenuItem {
            text: page.t("Notification settings…", "Impostazioni delle notifiche…")
            icon: "configure"
            onClicked: NgHistory.openPage("kcm_ngnotifications", "kcm_notifications")
        }
    }

    Flickable {
        id: flick
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            bottom: foot.top
            leftMargin: NgLook.px(12)
            rightMargin: NgLook.px(12)
            bottomMargin: NgLook.px(8)
        }
        contentWidth: width
        contentHeight: inside.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Kirigami.WheelHandler {
            target: flick
        }
        onHeightChanged: filling.restart()
        // (always there when the list goes on: cut between two groups it looks complete)
        T.ScrollBar.vertical: T.ScrollBar {
            id: bar
            parent: page
            x: flick.x + flick.width + NgLook.px(2)
            y: flick.y + NgLook.px(4)
            height: flick.height - NgLook.px(8)
            implicitWidth: NgLook.px(9)
            minimumSize: 0.08
            hoverEnabled: true
            visible: size < 1
            contentItem: Item {
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: NgLook.px(bar.hovered || bar.pressed ? 6 : 4)
                    height: parent.height
                    radius: width / 2
                    color: Qt.alpha(NgLook.ink, bar.hovered || bar.pressed ? 0.6 : 0.38)
                }
            }
        }

        Item {
            id: inside
            width: flick.width
            height: page.keeping ? keep.implicitHeight : column.implicitHeight
            onHeightChanged: filling.restart()

            Column {
                id: column
                width: parent.width
                visible: !page.keeping
                topPadding: NgLook.px(8)
                spacing: NgLook.px(10)

                Rectangle {
                    width: parent.width
                    visible: page.trouble.length > 0
                    implicitHeight: said.implicitHeight + NgLook.px(18)
                    radius: NgLook.px(14)
                    color: Qt.alpha(NgLook.amber, 0.16)
                    NgLabel {
                        id: said
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            margins: NgLook.px(14)
                        }
                        text: page.trouble
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                    }
                }
                NgGroup {
                    id: now
                    width: parent.width
                    page: page
                    name: "now"
                    title: page.t("Now", "Adesso")
                }
                NgGroup {
                    id: chat
                    width: parent.width
                    page: page
                    name: "chat"
                    title: page.t("Conversations", "Conversazioni")
                }
                NgGroup {
                    id: system
                    width: parent.width
                    page: page
                    name: "system"
                    title: page.t("System and programs", "Sistema e programmi")
                }
                NgGroup {
                    id: file
                    width: parent.width
                    page: page
                    name: "file"
                    title: page.t("Files", "File")
                }
            }
            NgKeep {
                id: keep
                width: parent.width
                visible: page.keeping
                // (hidden it must not keep the keyboard)
                enabled: page.keeping
                onFinished: page.keeping = false
            }
        }
    }

    ColumnLayout {
        anchors.centerIn: flick
        visible: page.empty && !page.keeping
        spacing: NgLook.px(8)
        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: NgLook.px(34)
            implicitHeight: NgLook.px(34)
            source: NotificationManager.Server.valid ? "checkmark-symbolic" : "notifications-disabled-symbolic"
            isMask: true
            color: NgLook.soft
        }
        NgLabel {
            Layout.alignment: Qt.AlignHCenter
            text: NotificationManager.Server.valid ? page.t("Nothing to look at", "Niente da vedere") : page.t("Notifications are shown by another program", "Le notifiche le mostra un altro programma")
        }
    }

    ColumnLayout {
        id: foot
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: NgLook.px(14)
            rightMargin: NgLook.px(12)
            bottomMargin: NgLook.px(10)
        }
        spacing: NgLook.px(10)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: NgLook.line
        }
        NgQuiet {
            Layout.fillWidth: true
            settings: page.settings
            silent: page.silent
        }
    }
}
