/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The history as a column: conversations, system, files. What Plasma has now (NgRows) and what ng-notifyd keeps
// (NgHistory) are one list here: an entry known to both is shown once, with the buttons of the notification while it lives.

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.extras as PlasmaExtras
import plasma.applet.org.kde.plasma.notifications

FocusScope {
    id: page

    required property NgRows rows
    required property NotificationManager.Settings settings
    property bool shown: false
    property bool keeping: false

    property var byKey: ({})
    readonly property var nothing: ({ title: "", buttons: [] })
    // how many entries wait for him, how many can be cleared
    property int openCount: 0
    property int clearable: 0
    property int silent: 0
    // the groups he opened or closed himself, until the list is closed
    property var chosen: ({})
    property var busy: ({})
    property string trouble
    readonly property bool empty: !chat.visible && !system.visible && !file.visible
    // as high as what is in it
    readonly property real wantedHeight: (keeping ? keep.implicitHeight : empty ? NgLook.px(190) : column.implicitHeight) + foot.implicitHeight + NgLook.px(40)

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
            for (const group of [chat, system, file]) {
                group.pastShown = 4;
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
        function onChanged() {
            if (!soon.running) {
                soon.start();
            }
        }
    }
    Connections {
        target: NgHistory
        function onChanged() {
            if (!soon.running) {
                soon.start();
            }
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
                entry.sub = solved ? t("%1 of %2 in use, %3%.", "Ne sono in uso %1 su %2, il %3 %.").arg(e.used).arg(e.limit).arg(e.value) : t("It reached %1%.", "Era arrivato al %1 %.").arg(e.peak);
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
                entry.sub = e.own ? t("Connect the charger.", "Collega l’alimentatore.") : t("since %1", Date.now() - e.begun < 43200000 ? "dalle %1" : "da %1").arg(NgHistory.when(e.begun));
                entry.buttons = e.own ? [{ id: "page", page: "kcm_ngpower", other: "kcm_powerdevilprofilesconfig", label: t("Energy", "Energia") }] : [{ id: "page", page: "kcm_ngbluetooth", other: "kcm_bluetooth", label: "Bluetooth" }];
            } else {
                entry.sub = t("It is at %1%.", "È al %1 %.").arg(e.value);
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
        entry.live = entry.buttons.length > 0 || entry.reply.length > 0 || !!entry.picture;
        return entry;
    }

    function showPast(e): var {
        const urls = (e.urls ?? []).filter(url => NgHistory.exists(url));
        const entry = {
            id: e.id, group: e.group, live: false, open: false, count: e.count, at: e.updated, time: NgHistory.when(e.updated), rows: [], icon: e.icon,
            title: e.title || (e.group === "chat" ? t("Message on %1", "Messaggio su %1").arg(e.appName || "") : e.appName || t("Notification", "Notifica")), sub: e.text ?? "", buttons: []
        };
        if (e.group === "file") {
            entry.buttons = fileButtons(urls, false);
            if ((e.urls ?? []).length > 0 && urls.length === 0) {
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
            if (row && (row.isJob || row.summary.length > 0)) {
                live.set(row.key, row);
                hushed += row.wasAddedDuringInhibition ? 1 : 0;
            }
        }
        const all = [];
        for (const e of NgHistory.entries) {
            const mine = (e.keys ?? []).map(key => live.get(key)).filter(Boolean);
            for (const row of mine) {
                live.delete(row.key);
            }
            if (e.state === "ignored") {
                continue;
            }
            const entry = e.watch ? showThing(e) : mine.length > 0 ? showRow(mine[mine.length - 1], e) : showPast(e);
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
        for (const entry of all) {
            known[entry.key] = entry;
        }
        byKey = known;

        for (const group of [chat, system, file]) {
            const mine = all.filter(entry => entry.group === group.name);
            const acts = mine.filter(entry => entry.live), past = mine.filter(entry => !entry.live).sort((a, b) => b.at - a.at);
            const waiting = mine.filter(entry => entry.open);
            group.take(acts.map(entry => entry.key), past.map(entry => entry.key));
            // what waits for him is never hidden in a closed group, unless he closes it
            group.opened = chosen[group.name] ?? (waiting.length > 0 || acts.length > 0 || all.length <= 6);
            group.figures = acts.filter(entry => entry.figure).slice(0, 3).map(entry => ({ symbol: entry.symbol, value: entry.figure, unit: entry.unit, wrong: entry.wrong, running: entry.running }));
            group.pictures = group.name === "file" ? acts.filter(entry => entry.picture).slice(0, 2).map(entry => entry.picture) : [];
            group.last = group.name === "chat" ? acts[0] ?? past[0] ?? null : null;
            if (group.name === "chat") {
                group.note = acts.length > 0 ? t("%1 new", acts.length === 1 ? "1 nuovo" : "%1 nuovi").arg(acts.length) : "";
            } else if (group.name === "file") {
                const going = waiting.length, fresh = acts.length - going;
                group.note = [going === 1 ? t("a copy going on", "copia in corso") : going > 1 ? t("%1 copies going on", "%1 copie in corso").arg(going) : "", fresh > 0 ? t("%1 new", fresh === 1 ? "1 nuovo" : "%1 nuovi").arg(fresh) : ""].filter(Boolean).join(", ");
            } else {
                const solved = mine.filter(entry => entry.solved).length;
                group.note = waiting.length > 0 ? t("%1 to look at", "%1 da vedere").arg(waiting.length) : solved > 0 ? t("%1 solved", solved === 1 ? "1 risolto" : "%1 risolti").arg(solved) : "";
            }
        }
        openCount = all.filter(entry => entry.open).length;
        clearable = all.filter(entry => !entry.open).length;
        silent = hushed;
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
        for (const row of entry.rows.slice()) {
            rows.close(row);
        }
        if (entry.id) {
            NgHistory.dismiss(entry.id);
        }
    }
    function clearAll() {
        for (const entry of Object.values(byKey)) {
            // (one that is followed keeps its card, and the notification behind it)
            if (!entry.open) {
                for (const row of entry.rows.slice()) {
                    rows.close(row);
                }
            }
        }
        NgHistory.clear();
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
            text: menu.entry.open ? page.t("Ignore until it is solved", "Ignora finché non si risolve") : page.t("Remove from the list", "Togli dall’elenco")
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

        Item {
            id: inside
            width: flick.width
            height: page.keeping ? keep.implicitHeight : column.implicitHeight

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
                onBack: page.keeping = false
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
