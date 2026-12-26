/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The history as a column: at the top what goes on now and what waits for him, then one timeline, the newest first, with the latest things already open.
// What Plasma has now (NgRows) and what ng-notifyd keeps (NgHistory) are one list here: an entry known to both is shown once, with the buttons
// of the notification while it lives.

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import plasma.applet.org.morzilla.ngnotify

FocusScope {
    id: page

    required property NgRows rows
    required property NotificationManager.Settings settings
    property bool shown: false
    property bool keeping: false
    // the captures of the screen, instead of the list
    property bool browsing: false
    readonly property bool aside: keeping || browsing

    property var byKey: ({})
    readonly property var nothing: ({ title: "", buttons: [], group: "system" })
    // how many entries can be cleared
    property int clearable: 0
    property int silent: 0
    property var busy: ({})
    property string trouble
    readonly property bool empty: nowList.count + pinList.count + pastList.count === 0 && !sift.active

    // What came after this moment is new to him: it is what he had seen when the column was closed
    property real since: 0
    property real openedAt: 0
    // the entries that are open by themselves, chosen when the column opens (see choose), and what he opened or closed himself until it closes
    property var wide: ({})
    property var chosen: ({})
    property bool choosing: false
    // answers half written, by the notification they are for
    property var drafts: ({})
    // a notification that was here before the service took it in keeps its key: its entry stays the same one
    property var aliases: ({})
    // what of it is shown, what was there when he chose that, and the categories where something is new
    readonly property NgSift sift: NgSift {
        onTurned: page.narrow()
    }
    property var before: ({})
    property var news: ({})
    property var kinds: []
    // the programs there are, the days, and how many the filter hides
    property var programs: []
    property var days: []
    property int unshown: 0
    // how many are new, among those of the chosen categories, and whether there is something to answer
    property int unseen: 0
    property bool anyTodo: false
    // the programs without popups for a while
    property var muted: []
    // not pinned any more, as long as he can think again: {id: true}
    property var loose: ({})
    // how many of the list are to come back
    property int laterCount: 0
    // the first ones that were found, open
    property var foundWide: ({})
    // what is finished in the list as it is now: what "clear" takes away
    property var finished: []
    // what came above what he is reading, by its key
    property var over: ({})
    readonly property int above: Object.keys(over).length
    // what came in a hidden kind while the column was open the last time: he has not seen it
    property var late: ({})
    // when each entry was, as it was made last, all of them, and those he has missed
    property var lot: []
    property var moments: ({})
    property var hidden: ({})
    // the last of the timeline that is shown: what comes does not push it out while he is at the list
    property real oldest: Infinity
    property string note
    property int pastCount: 0
    // how many a page of the timeline has: more on a high screen
    readonly property int pageful: Math.max(24, Math.ceil(height / NgLook.px(34)) + 4)
    property int most: pageful
    // (with an empty list the keyboard is here. The page itself would hand it to the button that had it last, also a hidden one)
    Item {
        id: rest
        anchors.fill: parent
        Accessible.role: Accessible.Pane
        Accessible.name: page.t("Notifications", "Notifiche") + ", " + (page.note || page.t("nothing new", "niente di nuovo"))
    }
    Component.onCompleted: {
        NgLook.around = page;
        // (made in a quiet moment, as it will be at the first opening, which is quicker so)
        since = rows.lastRead.getTime() || Date.now();
        choosing = true;
        rebuild();
    }
    onShownChanged: {
        if (!shown) {
            // (what he has just taken away goes, while the clipboard's history is still at hand)
            shotsPage.settle();
        }
        NgClips.watch(shown);
        if (shown) {
            NgLook.around = page;
            since = rows.lastRead.getTime() || Date.now();
            openedAt = Date.now();
            late = rows.missed;
            rows.missed = {};
            choosing = true;
            NgHistory.refresh();
            rebuild();
        } else {
            wide = {};
            chosen = {};
            aliases = {};
            menu.close();
            toast.finish();
            sift.reset();
            news = {};
            over = {};
            oldest = Infinity;
            keeping = false;
            browsing = false;
            trouble = "";
            slide.stop();
            halt();
            anchor = null;
            flick.room = 0;
            flick.contentY = 0;
            most = Qt.binding(() => pageful);
        }
    }
    // (what is not in the list is not seen: it has its popup)
    Binding {
        target: page.rows
        property: "lens"
        value: page.shown && page.sift.active ? page : null
        restoreMode: Binding.RestoreNone
    }
    Timer {
        // (what changes says so itself: this is for the hours that pass and the files that go. With hundreds shown it is long work)
        interval: pastList.count > 100 ? 20000 : 5000
        repeat: true
        running: page.shown
        onTriggered: {
            NgHistory.refresh();
            NgClips.look();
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

    Connections {
        target: NgClips
        enabled: page.shown
        function onChanged() {
            if (!soon.running) {
                soon.start();
            }
        }
    }
    NgCaptures {
        id: captures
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
    readonly property var kindNames: NgLook.dict(NgHistory.categories.map(kind => [kind.id, kind.longName]))
    function kindName(kind: string): string {
        return kindNames[kind] ?? "";
    }

    // --- what is open

    function isWide(key: string): bool {
        const entry = byKey[key];
        if (entry && (entry.later || entry.pinned)) {
            // (a line, as long as he does not open it)
            return chosen[key] === true;
        }
        return chosen[key] ?? (sift.words ? key in foundWide : key in wide);
    }
    function toggle(row: NgEntry) {
        const all = Object.assign({}, chosen);
        all[row.key] = !row.opened;
        keepStill(row);
        chosen = all;
    }
    // about how high an entry is when it is open
    function tall(entry): real {
        const lines = Math.min(8, Math.ceil((entry.sub ?? "").length / 42));
        return NgLook.px(52 + 16 * lines + (entry.picture ? (entry.large ? 102 : 30) : 0) + (entry.buttons.length > 0 ? 38 : 0) + (entry.reply ? 40 : 0));
    }
    // What he has not seen yet, and the latest ones as long as they fit in what he sees first, three at least
    function choose(waiting, past) {
        const all = {};
        let room = (flick.height > 0 ? flick.height : Screen.height * 0.8) - waiting.reduce((sum, entry) => sum + Math.max(NgLook.px(entry.gauge ? 155 : 100), tall(entry)), 0), more = true;
        past.slice(0, pageful).forEach((entry, i) => {
            room -= tall(entry);
            more = more && (i < 3 || room > 0);
            if (more || entry.fresh || drafts[entry.draft]) {
                all[entry.key] = true;
            }
        });
        wide = all;
    }
    // Beside the windows the column can be open for days. When he comes back after a while, what he had seen is not all open any more
    HoverHandler {
        id: here
        property real gone: 0
        onHoveredChanged: {
            gone = hovered ? 0 : Date.now();
        }
    }
    Timer {
        interval: 60000
        repeat: true
        running: page.shown && here.gone > 0
        onTriggered: {
            if (Date.now() - here.gone > 5 * 60000 && !page.aside && !page.holds(inside)) {
                page.since = Math.max(page.since, here.gone);
                here.gone = 0;
                page.choosing = true;
                page.rebuild();
            }
        }
    }

    // --- the timeline

    // Over the timeline, on the same rail: what is to come back, the last first
    function placeLater(list, waits: bool) {
        list.forEach((entry, i) => {
            entry.section = t("Later", "Più tardi");
            entry.mark = i === 0 && waits ? { section: entry.section } : {};
            entry.air = 0;
            entry.first = i === 0;
            entry.last = i === list.length - 1 && pastCount === 0;
            entry.hour = NgHistory.clock(entry.until);
            entry.day = NgHistory.shortDay(entry.until);
            entry.fresh = false;
        });
    }
    // What stands on the rail before each entry. All of it is reckoned anew every few seconds: an hour or midnight may pass while it is open
    function place(list, waits: bool) {
        const moment = Date.now(), today = new Date(moment).toDateString(), hour = 3600000;
        let last = null, lastDay = "", section = "";
        const names = {};
        list.forEach((entry, i) => {
            const date = new Date(entry.at), day = date.toDateString();
            const name = names[day] ?? (names[day] = NgHistory.day(entry.at));
            const its = entry.at > moment - hour ? "latest" : day;
            const silence = last ? (last.at - entry.at) / hour : 0, same = last && lastDay === day;
            const long = same && silence >= 3 ? t("%1 hours earlier", "%1 ore prima").arg(Math.round(silence)) : "";
            entry.mark = {};
            // (up to 14 px more for up to three hours)
            entry.air = NgLook.px(Math.min(14, 7 * silence));
            if (its !== section) {
                entry.mark = { section: its === "latest" ? t("Last hour", "Ultima ora") : name, since: long };
            } else if (long) {
                entry.mark = { gap: long, hours: silence };
            } else if (day === today && its !== "latest" && date.getHours() !== new Date(last.at).getHours()) {
                entry.mark = { hour: NgHistory.clock(new Date(date.getFullYear(), date.getMonth(), date.getDate(), date.getHours() + 1).getTime()) };
            }
            entry.section = its === "latest" ? t("Last hour", "Ultima ora") : name;
            // (the first is said over the list, unless something else comes first)
            if (i === 0 && !waits) {
                entry.mark = {};
            }
            entry.first = i === 0 && laterCount === 0;
            entry.last = i === list.length - 1 && list.length === pastCount;
            entry.hour = NgHistory.clock(entry.at);
            last = entry;
            lastDay = day;
            section = its;
        });
    }

    function isFresh(entry): bool {
        return entry.at > since || entry.keys.some(key => key in late);
    }

    // They say the same. (`past` is what they are written from)
    function same(entry, before): bool {
        for (const what in entry) {
            const now = entry[what], was = before[what];
            if (now !== was && what !== "past" && !(typeof now === "object" && typeof was === "object" && JSON.stringify(now) === JSON.stringify(was))) {
                return false;
            }
        }
        return true;
    }
    // The same delegates stay for the same entries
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
    ListModel {
        id: nowList
    }
    ListModel {
        id: pinList
    }
    // (what is to come back, then the timeline)
    ListModel {
        id: pastList
    }

    // What he is reading stays where it is, whatever comes or goes above it
    property Item anchor: null
    // (how far it is from the top of what he sees)
    property real anchorAt: 0
    property bool settling: false
    function keepStill(item: Item) {
        if (browsing) {
            // (it stays where it was until he is back)
            anchor = item;
            return;
        }
        anchor = item;
        anchorAt = item ? item.mapToItem(inside, 0, 0).y - flick.contentY : 0;
    }
    // the entry he is at (the pointer, the keyboard, a half written answer), or the first in sight when he has scrolled. One that is
    // told again goes up to the top, and is not followed there. @p stay: the place of each entry now (its `spot`)
    function pick(stay): Item {
        if (browsing) {
            return anchor && anchor.key in stay ? anchor : null;
        }
        const all = [];
        for (const items of [nowItems, pinItems, pastItems]) {
            for (let i = 0; i < items.count; ++i) {
                const item = items.itemAt(i);
                if (item && item.key in stay && stay[item.key] === byKey[item.key]?.spot) {
                    all.push(item);
                }
            }
        }
        const top = item => item.mapToItem(inside, 0, 0).y, holding = holder(all);
        return all.find(item => item.typing) ?? all.find(item => item.held || item === holding) ?? (flick.contentY > NgLook.px(8) ? all.find(item => top(item) + item.height > flick.contentY + NgLook.px(20)) : null) ?? null;
    }
    function settle() {
        if (anchor && shown && !browsing) {
            const to = Math.max(0, anchor.mapToItem(inside, 0, 0).y - anchorAt);
            settling = true;
            // (a short list has nothing below to scroll to: there is room for it all the same)
            flick.room = to > 0 ? to + flick.height : 0;
            flick.contentY = to;
            settling = false;
        }
    }
    Connections {
        target: page.anchor
        function onYChanged() {
            page.settle();
        }
    }

    // The mark of what he is reading, over the list
    property string reading
    property bool readingNow: true
    function look() {
        let text = "", inNow = nowList.count + pinList.count + muted.length > 0;
        const top = flick.contentY - timeline.y;
        for (let i = 0; i < pastItems.count; ++i) {
            const item = pastItems.itemAt(i);
            if (item && item.entry.section && ((i === 0 && !inNow) || item.y <= top + NgLook.px(6))) {
                text = item.entry.section;
                inNow = false;
            } else if (item && item.y > top) {
                break;
            }
        }
        reading = inNow ? t("Now", "Adesso") : text;
        readingNow = inNow;
    }

    // Where the rail is, in whole steps of the screen
    function crisp(size: real): real {
        return Math.round(size * NgLook.ratio) / NgLook.ratio;
    }
    readonly property real railTimes: Math.ceil(Math.max(morning.advanceWidth, evening.advanceWidth)) + 1
    // (the node and the rail are both an even number of steps, so that one is in the middle of the other)
    readonly property real railNode: 2 * Math.round(NgLook.px(24) * NgLook.ratio / 2) / NgLook.ratio
    readonly property real railGlyph: 2 * Math.round(NgLook.px(14) * NgLook.ratio / 2) / NgLook.ratio
    readonly property real railDot: 2 * Math.round(NgLook.px(8) * NgLook.ratio / 2) / NgLook.ratio
    readonly property real railWidth: 2 * Math.max(1, Math.round(0.8 * NgLook.ratio * NgLook.zoom)) / NgLook.ratio
    readonly property real railAt: crisp(flick.x + x + railTimes + NgLook.px(8) + railNode / 2) - flick.x - x
    readonly property real railEnd: railAt + railNode / 2 + NgLook.px(8)
    component Hours: TextMetrics {
        font.family: NgLook.family
        font.pixelSize: NgLook.px(12)
        font.features: ({ "tnum": 1 })
    }
    Hours {
        id: morning
        text: NgHistory.clock(new Date(2026, 0, 1, 10, 58).getTime())
    }
    Hours {
        id: evening
        text: NgHistory.clock(new Date(2026, 0, 1, 22, 58).getTime())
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

    // What the filters, the menus and the categories know of an entry, of the history (@p e), of Plasma (@p row) or of both
    function traits(e, row): var {
        const its = e ?? row, facts = row?.facts ?? {};
        const title = row?.summary || e?.title || "", text = (row && !row.isJob ? row.plain : "") || e?.text || "";
        return {
            ref: e?.id ?? row.key, category: its.category, program: its.program, programName: e?.appName || row?.applicationName || "", programIcon: e?.icon || row?.applicationIconName || "",
            kindKey: e ? e.kindKey : row.notifyRcName ? row.event : "", watch: e?.watch ?? "", group: its.group,
            pinned: !!e?.pinned && !(e.id in loose), until: e?.until ?? 0, secret: e ? !!e.private || e.group === "chat" : !!facts.private,
            todo: !!row && (row.actionNames.length > 0 || row.hasReplyAction), told: { title: title, text: text },
            words: [title, text, e?.appName || row?.applicationName || ""].join(" ")
        };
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
        entry.message = row.category === "messages" || row.category === "mail";
        // (a picture of who writes, not the program's own icon again)
        entry.face = row.image && row.group === "chat" ? row.image : "";
        const picture = row.files.find(url => NgHistory.isPicture(url) && NgHistory.exists(url)) ?? (row.files.length === 1 && NgHistory.exists(row.files[0]) ? row.files[0] : undefined);
        entry.picture = picture;
        entry.large = !!picture && NgHistory.isPicture(picture);
        entry.draft = row.key;
        const buttons = [];
        for (let i = 0; i < row.actionNames.length; ++i) {
            buttons.push({ id: "invoke", name: row.actionNames[i], label: row.actionLabels[i] });
        }
        if (row.hasDefaultAction && !row.actionLabels.includes(row.defaultActionLabel)) {
            buttons.unshift({ id: "invoke", name: "default", label: row.defaultActionLabel || t("View", "Vedi") });
        }
        const code = NgHistory.codeIn(row.summary, row.plain);
        if (code) {
            buttons.unshift({ id: "code", code: code, symbol: "sign-copy", strong: true, label: t("Copy code", "Copia codice") });
        }
        entry.buttons = (buttons.length > 0 ? buttons : fileButtons(row.files, false)).slice(0, 3);
        if (row.files.length > 0 && !row.files.some(url => NgHistory.exists(url))) {
            entry.sub = t("The file is no longer there.", "Il file non c’è più.");
            entry.buttons = [];
        }
        showShots(entry, row.notifyRcName, row.event);
        entry.reply = row.hasReplyAction ? row.replyPlaceholderText || t("Reply to %1", "Rispondi a %1").arg(row.summary) : "";
        // (words alone are a line, whatever Plasma still thinks of them)
        entry.live = entry.buttons.length > 0 || entry.reply.length > 0 || !!entry.picture || row.isPressing;
        entry.open = entry.wrong = row.isPressing;
        return entry;
    }

    function showPast(e): var {
        const urls = (e.urls ?? []).filter(url => NgHistory.exists(url));
        const entry = {
            id: e.id, group: e.group, live: false, open: false, count: e.count, at: Math.max(e.updated, e.back ?? 0), time: NgHistory.when(Math.max(e.updated, e.back ?? 0)), rows: [], icon: e.icon,
            wrong: !!e.failed, title: e.title || e.appName || t("Notification", "Notifica"), sub: e.text ?? "", buttons: []
        };
        if ((e.private || e.group === "chat") && !e.title && !e.text) {
            entry.sub = t("Text not kept", "Testo non conservato");
        }
        if (e.group === "file") {
            entry.buttons = e.failed ? [] : fileButtons(urls, false);
            entry.picture = e.failed ? undefined : urls.find(url => NgHistory.isPicture(url));
            entry.large = !!entry.picture;
            if (!e.failed && (e.urls ?? []).length > 0 && urls.length === 0) {
                entry.sub = t("The file is no longer there.", "Il file non c’è più.");
            }
        } else if (e.app && NgHistory.hasProgram(e.app)) {
            entry.buttons = [{ id: "app", app: e.app, label: t("Open %1", "Apri %1").arg(e.appName || "") }];
        }
        showShots(entry, e.rc ?? "", e.event ?? "");
        return entry;
    }

    // the captures of each entry, by its key (see NgCaptures)
    property var shotsOf: ({})
    // a capture of the screen shows its picture, also the one that is only in the clipboard, and those told with it
    function showShots(entry, rc: string, event: string) {
        if (!captures.isCapture(rc, event)) {
            return;
        }
        const shots = shotsOf[entry.id || "r:" + entry.rows[0]?.key] ?? [], there = shots.filter(shot => !shot.gone);
        entry.capture = true;
        entry.shots = there;
        if (there.length > 0) {
            entry.picture = there[0].url;
            entry.large = true;
            entry.direct = !!there[0].uuid;
            entry.video = there[0].video;
            if (entry.direct && !entry.buttons.some(button => button.id === "invoke")) {
                entry.buttons = [{ id: "shots", label: t("See the captures", "Guarda le catture"), strong: true }];
            }
        } else if (shots.length > 0 && !shots[0].url && NgClips.there && Date.now() - entry.at > 15000) {
            entry.sub = t("The picture is no longer in the clipboard’s history.", "L’immagine non è più nella cronologia degli appunti.");
        }
    }
    function gather(live) {
        const list = [], known = {};
        for (const e of NgHistory.entries) {
            (e.keys ?? []).forEach(key => known[key] = true);
            if (captures.isCapture(e.rc ?? "", e.event ?? "") && e.state !== "ignored" && e.state !== "hushed") {
                list.push({ key: e.id, id: e.id, event: e.event, title: e.title || e.appName || "", urls: e.urls ?? [], count: e.count ?? 1, created: e.created, updated: e.updated, shots: Array.from(typeof e.shots === "object" ? e.shots ?? [] : []).filter(shot => shot?.t > 0) });
            }
        }
        for (const row of live.values()) {
            if (!(row.key in known) && captures.isCapture(row.notifyRcName, row.event)) {
                list.push({ key: "r:" + row.key, id: "", event: row.event, title: row.summary, urls: row.files, count: 1, created: row.when, updated: row.when, shots: [{ t: row.when, k: row.key }] });
            }
        }
        shotsOf = captures.gather(list);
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
        gather(live);
        const all = [];
        const freed = {};
        for (const e of NgHistory.entries) {
            if (e.pinned && e.id in loose) {
                freed[e.id] = true;
            }
            const mine = (e.keys ?? []).map(key => live.get(key)).filter(Boolean);
            for (const row of mine) {
                live.delete(row.key);
            }
            if (e.state === "ignored" || e.state === "hushed" || rows.isLeaving(e, null)) {
                continue;
            }
            // (a memory is written out only when it is shown, below: there can be hundreds)
            // (what only says that it is back has not its words, nor its buttons)
            const its = mine.filter(row => !row.returned);
            const entry = e.watch ? showThing(e) : its.length > 0 ? showRow(its[its.length - 1], e) : { group: e.group, open: false, live: false, at: e.updated, past: e, rows: [], buttons: [] };
            entry.rows = mine;
            // (put off, and back: its place is when it came back)
            if (e.back > entry.at) {
                entry.at = e.back;
                entry.time = NgHistory.when(e.back);
            }
            Object.assign(entry, traits(e, its[its.length - 1] ?? null));
            // (pinned or put off: "clear" is not for it)
            entry.chosen = rows.isChosen(e);
            entry.later = entry.until > 0;
            entry.open = entry.open && !entry.later;
            entry.keys = e.keys ?? [];
            entry.key = aliases[e.id] ?? e.id;
            if (shown && entry.key === e.id && !(e.id in byKey)) {
                const own = mine.map(row => "r:" + row.key).find(key => key in byKey);
                if (own) {
                    aliases[e.id] = entry.key = own;
                }
            }
            all.push(entry);
        }
        for (const row of live.values()) {
            if (rows.isLeaving(null, row)) {
                continue;
            }
            const entry = Object.assign(showRow(row, null), traits(null, row));
            entry.key = "r:" + row.key;
            entry.keys = [row.key];
            all.push(entry);
        }
        // (while he writes in it, it stays where it is: it goes up when he is done)
        const writing = shown ? stops().find(item => item.typing)?.entry : null;
        for (const entry of all) {
            if (entry.key === writing?.key && !entry.open && !writing.open) {
                entry.at = writing.at;
            }
        }
        const now = {};
        all.forEach(entry => now[entry.key] = entry.at);
        moments = now;

        lot = all;
        loose = freed;
        const there = {}, fresh = {}, unread = {}, out = {}, makers = {};
        for (const entry of all) {
            entry.fresh = !entry.later && isFresh(entry);
            there[entry.category] = true;
            if (entry.program) {
                makers[entry.program] = makers[entry.program] ?? { program: entry.program, name: entry.programName || entry.program, icon: entry.programIcon };
            }
            // (what goes on is no news)
            if (entry.fresh && !entry.open) {
                fresh[entry.category] = true;
            }
            if (!seen(entry) && !(entry.at <= before[entry.key])) {
                out[entry.key] = true;
                entry.keys.forEach(key => unread[key] = true);
            }
        }
        kinds = NgHistory.categories.map(kind => kind.id).filter(kind => kind in there || kind in sift.kinds);
        programs = Object.values(makers).sort((a, b) => a.name.localeCompare(b.name));
        news = fresh;
        hidden = out;
        if (shown) {
            rows.missed = unread;
        }
        const moment = Date.now();
        muted = NgHistory.silenced.filter(one => one.until > moment);
        unseen = all.filter(entry => entry.fresh && !entry.open && sift.sorts(entry)).length;
        anyTodo = all.some(entry => entry.todo && !entry.open);
        unshown = all.filter(entry => !seen(entry) && (!sift.words || NgHistory.matches(sift.words, entry.words))).length;
        const later = all.filter(entry => entry.later && seen(entry)).sort((a, b) => b.until - a.until);
        const pins = all.filter(entry => entry.pinned && !entry.later && !entry.open && seen(entry)).sort((a, b) => b.at - a.at);
        const waiting = all.filter(entry => entry.open && seen(entry)).sort((a, b) => ((b.wrong ? 1 : 0) - (a.wrong ? 1 : 0)) || b.at - a.at);
        let past = all.filter(entry => !entry.open && !entry.later && !entry.pinned && seen(entry)).sort((a, b) => b.at - a.at);
        pastCount = past.length;
        laterCount = later.length;
        past.forEach(entry => entry.spot = entry.at);
        waiting.forEach(entry => entry.spot = "now");
        pins.forEach(entry => entry.spot = "pin");
        later.forEach(entry => entry.spot = "later");
        const stay = {}, daily = {};
        waiting.concat(pins, later, past).forEach(entry => stay[entry.key] = entry.spot);
        past.forEach((entry, i) => {
            const day = new Date(entry.at).toDateString();
            daily[day] = daily[day] ?? { day: day, name: capital(NgHistory.shortDay(entry.at)), index: i, key: entry.key };
        });
        days = Object.values(daily);
        const reading = shown ? pick(stay) : null;
        past = past.slice(0, Math.max(most, reading ? past.filter(entry => entry.at >= oldest).length : 0));
        oldest = past.length > 0 ? past[past.length - 1].at : Infinity;
        // (a memory is written out only when it is shown)
        const write = entry => entry.past ? Object.assign({}, entry, showPast(entry.past), { at: entry.at }) : entry;
        past = past.map(write);
        const comes = later.map(write), pinned = pins.map(write);
        const over = waiting.length + pinned.length + muted.length > 0;
        placeLater(comes, over);
        place(past, over || comes.length > 0);
        foundWide = NgLook.dict((sift.words ? past.slice(0, 6) : []).map(entry => [entry.key, true]));
        if (choosing) {
            choose(waiting, past);
            // (at the login the service may not have answered yet)
            choosing = NgHistory.entries.length === 0 && Date.now() - openedAt < 3000;
        }

        const known = {}, come = {};
        for (const entry of waiting.concat(past)) {
            known[entry.key] = entry;
            // (what waited in front of him was open too)
            if (shown && !(entry.key in wide) && (entry.at > openedAt || (byKey[entry.key]?.open && !entry.open))) {
                come[entry.key] = true;
            }
        }
        for (const entry of comes.concat(pinned)) {
            known[entry.key] = entry;
        }
        if (Object.keys(come).length > 0) {
            wide = Object.assign({}, wide, come);
        }
        const order = waiting.concat(pinned, comes, past).map(entry => entry.key);
        // (told again it is news too)
        const at = reading ? order.indexOf(reading.key) : -1, came = {};
        order.slice(0, Math.max(0, at)).forEach(key => {
            if (key in page.over || (known[key].at > openedAt && (!(key in byKey) || (!known[key].open && known[key].at > byKey[key].at)))) {
                came[key] = true;
            }
        });
        page.over = came;
        keepStill(at >= 0 ? reading : null);
        if (at < 0) {
            flick.room = 0;
        }
        // (a memory that says the same stays the same one: there can be hundreds, and nothing of them is reckoned anew)
        for (const key in known) {
            if (known[key].past && byKey[key]?.past && same(known[key], byKey[key])) {
                known[key] = byKey[key];
            }
        }
        // (an entry that is not in `byKey` any more lets the keyboard go at once)
        const stood = shown ? stops() : [], holding = holder(stood), held = holding?.entry?.key;
        byKey = known;
        sync(nowList, waiting.map(entry => entry.key));
        sync(pinList, pinned.map(entry => entry.key));
        const line = comes.concat(past).map(entry => entry.key), some = going ? pastList.count + 8 : line.length;
        ahead = line.slice(some);
        sync(pastList, line.slice(0, some));

        if (writing && !stops().some(item => item.typing)) {
            // (its program took it back while he was writing: the letters that follow are no commands)
            rest.forceActiveFocus(Qt.OtherFocusReason);
        } else if (held && held in known && !holder(stops())) {
            // (pinned, it is another item: the keyboard goes with it)
            focusOn(held, byKeys ? Qt.TabFocusReason : Qt.OtherFocusReason);
        } else if (held && !(held in known) && byKeys) {
            // (it went, as a capture taken away on its page: on from the one that has its place)
            const left = stops();
            (left[Math.min(stood.indexOf(holding), left.length - 1)] ?? rest).forceActiveFocus(Qt.TabFocusReason);
        }

        const running = waiting.filter(entry => entry.rows.some(row => row.isRunning)).length, toSee = waiting.length - running;
        note = [toSee > 0 ? t("%1 to look at", "%1 da vedere").arg(toSee) : "", running > 0 ? t("%1 in progress", "%1 in corso").arg(running) : ""].filter(Boolean).join(", ");
        // (the same measure as NgRows.clear, for the kind that is shown)
        finished = all.filter(entry => !entry.open && !entry.chosen && seen(entry) && (entry.rows.length === 0 || entry.solved || entry.rows.some(row => row.isOver)));
        clearable = finished.length;
        silent = hushed;
        look();
    }
    // What is over goes; only what he sees when not all of it is shown
    function clear() {
        // (told again a moment ago: its popup is still there)
        const going = finished.filter(entry => entry.solved || !entry.rows.some(row => !row.isOver));
        away(going, t("%1 removed", going.length === 1 ? "%1 tolta" : "%1 tolte").arg(going.length));
    }
    // (what waits for him or goes on is there whatever is chosen)
    function seen(entry): bool {
        return entry.open || !sift.active || sift.lets(entry);
    }
    // of what comes while the column is open
    function letsRow(row): bool {
        return sift.lets(Object.assign(traits(null, row), { fresh: true }));
    }
    // he has chosen something else to see
    function narrow() {
        halt();
        // (what he has missed so far stays missed until it is shown)
        const all = Object.assign({}, moments);
        for (const entry of lot) {
            if (entry.key in hidden && !seen(entry)) {
                delete all[entry.key];
            }
        }
        before = all;
        anchor = null;
        oldest = Infinity;
        flick.room = 0;
        flick.contentY = 0;
        most = Qt.binding(() => pageful);
        rebuild();
        flick.contentY = 0;
    }
    function showAll() {
        const words = sift.asked, seeking = sift.seeking;
        sift.reset();
        sift.asked = words;
        sift.seeking = seeking;
        narrow();
    }
    // a job went on: its card alone, many times a second
    function step(row) {
        const key = "r:" + row.key;
        if (key in byKey) {
            byKey = Object.assign({}, byKey, { [key]: Object.assign({}, byKey[key], showRow(row, null)) });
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
    // the one of them that has it. (There can be hundreds)
    function holder(items): Item {
        for (let one = focused; one; one = one.parent) {
            if (items.includes(one)) {
                return one;
            }
        }
        return null;
    }
    // where the arrows stop: what waits for him, then the timeline
    function stops(): var {
        const list = [];
        for (let i = 0; i < nowItems.count; ++i) {
            list.push(nowItems.itemAt(i));
        }
        for (let i = 0; sift.seeking && i < slimItems.count; ++i) {
            list.push(slimItems.itemAt(i));
        }
        for (let i = 0; i < pinItems.count; ++i) {
            list.push(pinItems.itemAt(i)?.button);
        }
        for (let i = 0; i < pastItems.count; ++i) {
            list.push(pastItems.itemAt(i)?.button);
        }
        if (further.visible) {
            list.push(further);
        }
        return list.filter(item => item?.visible);
    }
    function go(by: int): bool {
        const list = stops(), at = list.findIndex(item => holds(item));
        const next = aside ? null : at >= 0 ? list[at + by] : by > 0 ? list[0] : holds(foot) ? list[list.length - 1] : null;
        next?.forceActiveFocus(Qt.TabFocusReason);
        return !!next;
    }
    // @p keyed: he came with the keyboard, and sees where it is
    function enter(keyed: bool) {
        ((keyed ? stops()[0] : null) ?? rest).forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
    }
    // the entry of a key has the keyboard again, after a menu
    function focusOn(key: string, how: int) {
        (stops().find(item => key && (item.key ?? item.entry?.key) === key) ?? rest).forceActiveFocus(how);
    }
    // he goes about with the keyboard: what he is at shows its commands
    property bool byKeys: false
    // what has the keyboard is always in sight
    onFocusedChanged: {
        if (focused && focused.visualFocus !== undefined) {
            byKeys = focused.visualFocus;
        }
        if (shown && focused && holds(inside)) {
            // (clear of the edges, where the list fades out)
            const top = focused.mapToItem(inside, 0, 0).y - NgLook.px(24), foot = top + focused.height + NgLook.px(58);
            if (top < flick.contentY) {
                flick.contentY = Math.max(0, top);
            } else if (foot > flick.contentY + flick.height) {
                flick.contentY = Math.max(0, Math.min(top, Math.min(foot, flick.contentHeight) - flick.height));
            }
        }
    }
    // The page of the captures, from one of them: the list is as he left it when he comes back
    property string cameFrom
    function browse(row: NgEntry) {
        halt();
        keepStill(row);
        cameFrom = row.key;
        keyed = row.button.visualFocus;
        shotsPage.begin(captures.all.filter(shot => shot.key === (row.entry.id || row.key)));
        browsing = true;
    }
    property bool keyed: false
    onBrowsingChanged: {
        if (browsing) {
            shotsPage.enter(keyed);
        } else if (shown) {
            // (once the list is to be seen again: Qt gives the keyboard to its last entry)
            Qt.callLater(() => {
                if (anchor) {
                    settle();
                } else {
                    // (he took it away there: what was under it is in its place)
                    flick.contentY = Math.max(0, Math.min(flick.contentY, inside.height - flick.height));
                }
                const list = stops();
                const from = list.find(item => item.entry?.key === cameFrom) ?? (keyed ? list.find(item => item.mapToItem(inside, 0, 0).y >= flick.contentY) : null) ?? rest;
                from.forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
            });
        }
    }
    onKeepingChanged: {
        if (keeping) {
            halt();
            if (sift.seeking) {
                sift.seeking = false;
                sift.asked = "";
                narrow();
            }
            anchor = null;
            browsing = false;
        }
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
        } else if (event.key === Qt.Key_C && !(event.modifiers & ~Qt.ShiftModifier) || event.matches(StandardKey.Copy)) {
            copyText(entry);
        } else if (event.key === Qt.Key_P && !event.modifiers && canKeep(entry) && !entry.open) {
            pin(entry, !entry.pinned);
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
        case "shots":
            browse(stops().find(item => item.entry === entry)?.parent);
            break;
        case "page":
            NgHistory.openPage(what.page, what.other);
            break;
        case "code":
            NgHistory.copy(what.code, true);
            toast.say(t("Code copied", "Codice copiato"), "sign-copy", null, null);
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
            ((list[at + 1]?.entry ? list[at + 1] : list[at - 1]) ?? rest).forceActiveFocus(Qt.TabFocusReason);
        }
        away([entry], entry.watch && entry.live ? t("Ignored until it is solved", "Ignorata finché non si risolve") : t("Notification removed", "Notifica tolta"));
    }
    // They go from the list now, and from Plasma and the disk when he can no longer think again
    function away(entries, words: string) {
        toast.finish();
        rows.remove(entries.map(entry => ({ id: entry.id || entry.past?.id || "", rows: entry.rows })));
        toast.say(words, "sign-clear", () => {
            // (from the top he sees them come back)
            const top = flick.contentY <= NgLook.px(8);
            rows.undo();
            if (top) {
                rebuild();
                anchor = null;
                flick.contentY = 0;
            }
        }, () => rows.commit());
        rebuild();
    }
    function menuFor(entry, item: Item, at) {
        openMenu("entry", entry, item, at);
    }

    // --- the commands of an entry (see NgMenu, which calls them)

    readonly property alias menuFrom: menu.from
    readonly property alias menuOpen: menu.shown
    readonly property alias menuWhat: menu.what
    readonly property string menuKey: menu.shown ? menu.entry.key ?? "" : ""
    // @p at: where the pointer is, in @p item
    function openMenu(what: string, entry, item: Item, at) {
        const row = what === "later" ? pastItem(entry.key) : null;
        if (item && at) {
            // (a line of the list is not covered by its own menu)
            const p = item.mapToItem(menu, at.x, item.height < NgLook.px(56) ? item.height + NgLook.px(2) : at.y);
            menu.open(what, entry, item, p, null);
        } else {
            menu.open(what, entry, item, undefined, row);
        }
    }
    function pastItem(key: string): Item {
        return stops().find(item => item.key === key || item.entry?.key === key) ?? null;
    }
    // it can be pinned and put off: the history knows it, and it is not going on
    function canKeep(entry): bool {
        return NgHistory.there && !!entry.ref && canRemove(entry);
    }
    function canRemove(entry): bool {
        return !(entry.rows ?? []).some(row => row.isRunning);
    }
    // its words as they came, if they are there
    function textOf(entry): string {
        return [entry.told?.title || (entry.watch ? entry.title : ""), entry.told?.text || (entry.watch ? entry.sub : "")].filter(Boolean).join("\n");
    }
    function copyText(entry) {
        const text = textOf(entry);
        if (text) {
            NgHistory.copy(text, NgHistory.codeIn(entry.told.title, entry.told.text).length > 0);
            toast.say(t("Text copied", "Testo copiato"), "sign-copy", null, null);
        }
    }
    // the words of one that lives, or that he keeps, for the disk: only if he agreed (the service looks at that too)
    function wordsOf(entry): var {
        // (one that its program took back while the menu was open has nothing in it any more)
        const row = entry.rows.filter(row => row?.key && !row.returned).pop();
        // (brought back they go from the disk: "Undo" needs them)
        return row ? { title: row.summary, text: row.plain, urls: row.files.map(url => url.toString()) }
            : entry.secret && (entry.past?.kept || entry.rows.some(row => !row?.key)) ? { title: entry.told.title, text: entry.told.text, urls: Array.from(entry.past?.urls ?? []) } : {};
    }
    // one capture, of an entry that may stand for several
    function takeShot(shot) {
        if (shot.uuid && !captures.there.some(other => other.id !== shot.id && other.uuid === shot.uuid)) {
            NgClips.remove(shot.uuid);
        }
        const entry = byKey[shot.key] ?? Object.values(byKey).find(entry => entry.id && entry.id === shot.entry);
        const row = Array.from({ length: rows.count }, (_, i) => rows.at(i)).find(row => row && row.key === shot.told);
        if (shot.count > 1 && shot.entry) {
            // (first, so that the notification that is closed is not one less again)
            NgHistory.drop(shot.entry, shot.moment);
            if (row) {
                rows.close(row);
            }
        } else if (entry) {
            // (the page of the captures had its own moment to think again)
            toast.finish();
            rows.remove([{ id: entry.id, rows: entry.rows }]);
            rows.commit();
        } else {
            if (row) {
                rows.close(row);
            }
            if (shot.entry) {
                NgHistory.dismiss(shot.entry);
            }
        }
    }
    function fold(entry) {
        const all = Object.assign({}, chosen);
        delete all[entry.key];
        chosen = all;
    }
    function whenAsked(entry, then) {
        if (!NgHistory.asksFirst({ private: entry.secret, group: entry.group })) {
            menu.close();
            then();
        } else if (!menu.ask(entry, then)) {
            openMenu("ask", entry, pastItem(entry.key) ?? rest);
            menu.asked = then;
        }
    }
    // @p until: 0, it is where it was
    function putOff(entry, until: real) {
        const was = entry.until, words = wordsOf(entry);
        const act = () => {
            doing = "later";
            fold(entry);
            const day = NgHistory.shortDay(until), clock = NgHistory.clock(until), name = entry.title.length > 20 ? entry.title.slice(0, 19).trim() + "…" : entry.title;
            NgHistory.putOff(entry.ref, until, words);
            toast.say(!until ? t("Back in its place", "Rimessa al suo posto") : new Date(until).toDateString() === new Date().toDateString() ? t("%1 comes back at %2", "%1 torna alle %2").arg(name).arg(clock)
                : t("%1 comes back %2 at %3", "%1 torna %2 alle %3").arg(name).arg(day).arg(clock), "sign-later", () => NgHistory.putOff(entry.ref, was, words), null);
        };
        if (until) {
            whenAsked(entry, act);
        } else {
            act();
        }
    }
    function pin(entry, on: bool) {
        const words = wordsOf(entry);
        if (on) {
            whenAsked(entry, () => {
                doing = "pin";
                fold(entry);
                NgHistory.pin(entry.ref, true, words);
                toast.say(t("Pinned to the top", "Fissata in alto"), "sign-pin", () => NgHistory.pin(entry.ref, false), null);
            });
            return;
        }
        // (its text may be on the disk only as long as it is pinned: it goes when he can no longer think again)
        menu.close();
        toast.finish();
        const letIn = () => {
            const all = Object.assign({}, loose);
            delete all[entry.ref];
            loose = all;
            rebuild();
        };
        loose = Object.assign({}, loose, { [entry.ref]: true });
        toast.say(t("No longer pinned", "Non è più fissata"), "sign-pin", letIn, () => NgHistory.pin(entry.ref, false));
        rebuild();
    }
    function silence(entry) {
        const until = Date.now() + 3600000;
        NgHistory.silence(entry.program, entry.programName, until);
        toast.say(t("%1 is silent until %2", "%1 in silenzio fino alle %2").arg(entry.programName).arg(NgHistory.clock(until)), "sign-mute", () => NgHistory.unsilence(entry.program), null);
    }
    // @p kind: only this event of it, or ""
    function move(entry, kind: string, category: string) {
        const was = NgHistory.corrections[entry.program + (kind ? "|" + kind : "")] ?? "";
        NgHistory.setCategory(entry.program, kind, category);
        toast.say(category ? (kind ? t("These go to %1", "Questi avvisi vanno in %1") : t("%1 goes to %2", "%1 va in %2").arg(entry.programName)).arg(kindName(category)) : t("%1 is where it was", "%1 è dov’era").arg(entry.programName),
            category ? "kind-" + category : "sign-move", () => NgHistory.setCategory(entry.program, kind, was), null);
    }
    function undo() {
        if (toast.back) {
            toast.undo();
        }
    }
    // the history could not do it
    property string doing
    Connections {
        target: NgHistory
        enabled: page.shown
        function onRefused(ref, why) {
            toast.say(why === "full" ? (page.doing === "pin" ? page.t("At most 20 can be pinned", "Se ne possono fissare al massimo 20") : page.t("At most 50 can be put off", "Se ne possono rimandare al massimo 50"))
                : why === "past" ? page.t("That moment is over", "Quel momento è già passato") : page.t("This notification is no longer there", "Questa notifica non c’è più"), "sign-clear", null, null);
        }
    }

    // --- to a day, and the search

    function capital(text: string): string {
        return text.slice(0, 1).toUpperCase() + text.slice(1);
    }
    property string goal
    // the way to a far day takes a moment, a piece at a time: he is told
    property bool going: false
    // the keys of the entries that are still to be made on the way
    property var ahead: []
    // (he does something else: what is made stays)
    function halt() {
        reach.stop();
        if (going) {
            going = false;
            most = Math.max(pageful, pastList.count - laterCount);
            oldest = pastList.count > laterCount ? pastItems.itemAt(pastList.count - 1)?.entry?.at ?? Infinity : Infinity;
        }
    }
    function goTo(day: string) {
        goal = day;
        reach.turns = 0;
        reach.restart();
    }
    // (a day far away: its entries are made a few at a time, or the panel would stand still)
    Timer {
        id: reach
        property int turns: 0
        interval: 1
        onTriggered: {
            const day = page.days.find(one => one.day === page.goal), first = page.days[0];
            if (!day || !page.shown) {
                page.halt();
                return;
            }
            const wanted = Math.min(page.pastCount, day.index + page.pageful);
            if (pastList.count - page.laterCount < wanted && ++turns < 120) {
                page.going = true;
                page.anchor = null;
                if (page.ahead.length > 0) {
                    page.ahead.splice(0, 8).forEach(key => pastList.append({ key: key }));
                } else {
                    page.most = wanted;
                    page.rebuild();
                }
                restart();
                return;
            }
            page.halt();
            const item = page.pastItem(day.key)?.parent;
            if (item) {
                page.anchor = null;
                flick.room = 0;
                column.forceLayout();
                timeline.forceLayout();
                flick.contentY = day === first ? 0 : Math.max(0, Math.min(timeline.y + item.y - NgLook.px(4), flick.contentHeight - flick.height));
                if (page.byKeys) {
                    item.button.forceActiveFocus(Qt.TabFocusReason);
                }
            }
        }
    }
    function seek() {
        halt();
        keeping = false;
        browsing = false;
        sift.seeking = true;
        rebuild();
    }
    function endSeek() {
        // (one that he found and is at: he sees it among the others, and goes on from there)
        const found = byKeys ? stops().find(item => holds(item))?.entry?.key : undefined;
        sift.seeking = false;
        sift.asked = "";
        narrow();
        if (found && found in byKey) {
            focusOn(found, Qt.TabFocusReason);
        } else {
            enter(false);
        }
    }
    function lookFor(words: string) {
        if (words !== sift.asked) {
            sift.asked = words;
            narrow();
        }
    }

    // Over the list: the categories; then the mark of what he is reading, and the other filters
    NgStrip {
        id: strip
        page: page
        readonly property bool wanted: !page.keeping && !page.empty
        visible: wanted && !page.browsing
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            leftMargin: NgLook.px(12)
            rightMargin: NgLook.px(12)
        }
    }

    Flickable {
        id: flick
        anchors {
            left: parent.left
            right: parent.right
            top: strip.wanted ? strip.bottom : parent.top
            topMargin: strip.wanted ? NgLook.px(6) : 0
            bottom: foot.top
            leftMargin: NgLook.px(12)
            rightMargin: NgLook.px(12)
            bottomMargin: NgLook.px(8) + (toast.shown ? toast.height + NgLook.px(6) : 0)
        }
        visible: !page.browsing
        contentWidth: width
        property real room: 0
        contentHeight: Math.max(inside.height, room)
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        layer.enabled: edges.needed
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: edges
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        Kirigami.WheelHandler {
            target: flick
        }
        pixelAligned: true
        onContentYChanged: {
            // (he scrolls: from here on it is there that it stays)
            if (!page.settling) {
                page.keepStill(page.anchor);
                if (room > 0) {
                    room = contentY > 0 ? contentY + height : 0;
                }
            }
            page.look();
            // (he sees them now)
            if (contentY <= Math.max(0, timeline.y - NgLook.px(8))) {
                page.over = {};
            }
        }
        // (always there when the list goes on: cut between two entries it looks complete)
        T.ScrollBar.vertical: T.ScrollBar {
            id: bar
            parent: page
            x: flick.x + flick.width + NgLook.px(2)
            y: flick.y + NgLook.px(4)
            height: flick.height - NgLook.px(8)
            implicitWidth: NgLook.px(9)
            minimumSize: 0.08
            hoverEnabled: true
            visible: size < 1 && !page.browsing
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
            // (in a delegate `page` is its own)
            readonly property Item host: page
            width: flick.width
            height: page.keeping ? keep.implicitHeight : column.implicitHeight
            // (when all is in its place)
            onHeightChanged: Qt.callLater(page.look)

            Column {
                id: column
                width: parent.width
                visible: !page.keeping
                topPadding: NgLook.px(2)
                spacing: NgLook.px(8)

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
                // (while he looks for something, in one line)
                Repeater {
                    id: slimItems
                    model: page.sift.seeking ? nowList : null
                    delegate: NgSlim {
                        required property string key
                        width: column.width
                        entry: inside.host.byKey[key] ?? inside.host.nothing
                        onClicked: inside.host.endSeek()
                    }
                }
                Repeater {
                    id: nowItems
                    model: nowList
                    delegate: NgCard {
                        required property string key
                        visible: !inside.host.sift.seeking
                        readonly property bool typing: replying
                        readonly property bool held: over || typing || activeFocus
                        width: column.width
                        page: inside.host
                        entry: inside.host.byKey[key] ?? inside.host.nothing
                    }
                }
                Repeater {
                    model: page.muted.length
                    delegate: NgHushed {
                        required property int index
                        width: column.width
                        silence: inside.host.muted[index] ?? ({ name: "", until: 0 })
                        onEnded: NgHistory.unsilence(silence.program)
                    }
                }
                Repeater {
                    id: pinItems
                    model: pinList
                    delegate: NgEntry {
                        required property string key
                        width: column.width
                        page: inside.host
                        fixed: true
                        opened: inside.host.isWide(key)
                        entry: inside.host.byKey[key] ?? inside.host.nothing
                    }
                }
                Column {
                    id: timeline
                    width: parent.width
                    visible: pastList.count > 0
                    onYChanged: page.settle()
                    Repeater {
                        id: pastItems
                        model: pastList
                        delegate: NgEntry {
                            required property string key
                            width: timeline.width
                            page: inside.host
                            opened: inside.host.isWide(key)
                            entry: inside.host.byKey[key] ?? inside.host.nothing
                        }
                    }
                    NgButton {
                        id: further
                        readonly property int unshown: page.pastCount + page.laterCount - pastList.count
                        x: page.railEnd
                        visible: unshown > 0 || page.most > page.pageful
                        bare: true
                        text: unshown > 0 ? page.t("%1 more", unshown === 1 ? "Un’altra" : "Altre %1").replace("%1", unshown) : page.t("Show fewer", "Mostra meno")
                        onClicked: {
                            page.oldest = Infinity;
                            page.most = unshown > 0 ? page.most + 30 : Qt.binding(() => page.pageful);
                            page.rebuild();
                        }
                    }
                }
                // What is not here, and why
                Flow {
                    id: remains
                    x: found ? page.railEnd + NgLook.px(12) : NgLook.px(6)
                    width: parent.width - x - NgLook.px(6)
                    visible: page.sift.active
                    topPadding: NgLook.px(6)
                    spacing: NgLook.px(4)
                    readonly property bool found: pastList.count + pinList.count > 0
                    NgLabel {
                        height: NgLook.px(26)
                        width: Math.min(implicitWidth, remains.width)
                        small: true
                        text: remains.found ? page.t("%1 hidden by the filter", page.unshown === 1 ? "%1 nascosta dal filtro" : "%1 nascoste dal filtro").arg(page.unshown)
                            : page.sift.words && !page.sift.narrowed ? page.t("Nothing was found.", "Non ho trovato niente.") : page.t("No notification with these filters.", "Nessuna notifica con questi filtri.")
                        Accessible.role: Accessible.StaticText
                        Accessible.name: text
                        visible: !(remains.found && page.sift.words && !page.sift.narrowed) && (!remains.found || page.unshown > 0)
                    }
                    NgButton {
                        visible: page.sift.narrowed && page.unshown > 0
                        bare: true
                        implicitHeight: NgLook.px(26)
                        text: page.t("Show all", "Mostra tutte")
                        onClicked: page.showAll()
                    }
                    // (honest about what cannot be found)
                    NgLabel {
                        width: remains.width
                        topPadding: NgLook.px(2)
                        visible: page.sift.words.length > 0 && !NgHistory.rules.keepText
                        small: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        Accessible.role: Accessible.StaticText
                        Accessible.name: text
                        text: page.t("The text of chats and mail can be searched only until Plasma starts again, or if you pinned or put them off with their text.", "Il testo di chat e posta si cerca solo finché Plasma non riparte, o se le hai fissate o rimandate con il testo.")
                    }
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

    // Where the list goes on it fades out
    NgEdges {
        id: edges
        list: flick
        length: inside.height
    }

    NgShots {
        id: shotsPage
        anchors {
            left: flick.left
            right: flick.right
            top: parent.top
            bottom: foot.top
            bottomMargin: flick.anchors.bottomMargin
        }
        page: page
        captures: captures
        visible: page.browsing
        // (hidden it must not keep the keyboard)
        enabled: page.browsing
        onFinished: page.browsing = false
    }

    // What came above what he is reading does not move it: it is said here
    Rectangle {
        id: up
        readonly property bool wanted: page.above > 0 && !page.keeping
        visible: wanted
        anchors.horizontalCenter: flick.horizontalCenter
        y: flick.y + NgLook.px(6)
        width: upButton.implicitWidth
        height: upButton.implicitHeight
        radius: height / 2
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
        NgButton {
            id: upButton
            symbol: "go-up-symbolic"
            text: page.t("%1 just came", page.above === 1 ? "%1 appena arrivata" : "%1 appena arrivate").arg(page.above)
            onClicked: {
                page.anchor = null;
                slide.to = 0;
                slide.restart();
            }
        }
    }

    NgToast {
        id: toast
        anchors {
            left: parent.left
            right: parent.right
            bottom: foot.top
            leftMargin: NgLook.px(12)
            rightMargin: NgLook.px(12)
            bottomMargin: NgLook.px(8)
        }
    }

    NumberAnimation {
        id: slide
        target: flick
        property: "contentY"
        duration: Kirigami.Units.longDuration
        easing.type: Easing.OutCubic
    }

    ColumnLayout {
        anchors.centerIn: flick
        visible: page.empty && !page.aside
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

    NgMenu {
        id: menu
        page: page
        anchors.fill: parent
    }
}
