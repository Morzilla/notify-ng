/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What Plasma has now, one object for each notification and job (never grouped, never cut), and what of it is told to the
// history. The notifications of a portal, which the server does not announce, pass here too.

import QtQuick
import org.kde.notificationmanager as NotificationManager
import plasma.applet.org.morzilla.ngnotify

QtObject {
    id: root

    required property NotificationManager.Settings settings
    // anything in them is another
    signal changed
    // only the percentage of a running job
    signal stepped(var row)
    // when "do not disturb" began: what came silent before is of another time
    property real quietSince: 0
    readonly property int count: rows.count
    // What came since he last looked and has no popup any more. (Plasma's model counts nothing as long as one is still active,
    // and a critical one can be that for days)
    property date lastRead
    // what the column shows of them (something with `letsRow(row)`, or null: all), and what came meanwhile that is not in it (by its key): not
    // seen, whatever was seen since
    property var lens: null
    property var missed: ({})
    onMissedChanged: Qt.callLater(number)
    property int fresh: 0
    // critical ones that nobody closed
    property int pressing: 0
    onChanged: Qt.callLater(number)
    onLastReadChanged: Qt.callLater(number)
    function number() {
        let wait = 0;
        // (looked up once: there can be hundreds of entries)
        const read = lastRead.getTime();
        // (what came back is new as well. Plasma keeps the notification that said so out of the history, as one of a program it does not
        // know, unless the settings say otherwise: then that is counted below)
        const back = NgHistory.entries.filter(e => e.back > read), said = back.map(e => e.bell);
        let come = back.length;
        for (let i = 0; i < count; ++i) {
            const row = at(i);
            if (row && !row.isJob && !(row.isTransient && row.notifyRcName === "libnotificationmanager")) {
                come += !said.includes(row.key) && row.isOver && !row.isRead && (row.when > read || row.key in missed) ? 1 : 0;
                wait += row.isPressing ? 1 : 0;
            }
        }
        fresh = come;
        pressing = wait;
    }

    // The column shows it: not what the settings keep out of the history, nor what he said to ignore
    function holds(id: string, job: bool): bool {
        for (let i = 0; i < count; ++i) {
            const row = at(i);
            if (row && row.isJob === job && row.notificationId === id) {
                return isShown(row);
            }
        }
        return false;
    }
    function isShown(row): bool {
        return (!lens || row.isPressing || row.isRunning || lens.letsRow(row)) && (row.isJob || row.summary.length > 0) && !(row.isTransient && row.notifyRcName === "libnotificationmanager")
            && !NgHistory.entries.some(e => (e.state === "ignored" || e.state === "hushed") && (e.keys ?? []).includes(row.key));
    }
    // What was in the column in front of him is read, also when "do not disturb" ends
    function see() {
        for (let i = 0; i < count; ++i) {
            const row = at(i);
            if (row && !row.isJob && !row.isRead && !(row.key in missed) && isShown(row)) {
                row.model.read = true;
                // (it came without a popup, and must not have one now. A critical one waits on)
                if (row.wasAddedDuringInhibition && !row.isPressing && row.model.urgency !== NotificationManager.Notifications.CriticalUrgency) {
                    row.model.expired = true;
                }
            }
        }
    }

    function at(index: int): QtObject {
        return rows.objectAt(index);
    }

    // What is over goes, from Plasma and from the disk. What is still active stays, and is told again as the disk is empty now.
    // Whether there was something
    function clear(): bool {
        const keys = {}, entries = NgHistory.entries;
        for (const e of entries) {
            const waits = ["open", "eased", "unknown", "ignored"].includes(e.state);
            for (const key of e.watch ? e.keys ?? [] : []) {
                keys[key] = waits;
            }
            // (what he pinned or put off is his to take away)
            for (const key of isChosen(e) ? e.keys ?? [] : []) {
                keys[key] = true;
            }
        }
        const stay = [];
        let any = false;
        for (let i = count - 1; i >= 0; --i) {
            const row = at(i);
            if (row && (row.key in keys ? keys[row.key] : !row.isOver)) {
                stay.push(row);
            } else if (row) {
                any = true;
                close(row);
            }
        }
        any = any || entries.some(e => ["past", "solved", "untilRestart"].includes(e.state) && !isChosen(e) && !stay.some(row => (e.keys ?? []).includes(row.key)));
        NgHistory.clear();
        for (const row of stay.reverse()) {
            row.tell();
        }
        return any;
    }
    function isChosen(entry): bool {
        return !!entry.pinned || !!entry.until;
    }

    // --- taken away, with a moment to think again: Plasma's notifications are closed (and their programs told) when it is over

    // What goes: [{id, rows: [{key, when}], updated}]. The column does not show it (isLeaving), and says so with "Undo" as long as it
    // is there: it says too when it is over (commit). The timer is only for a column that does not
    property var leaving: []
    onLeavingChanged: changed()
    readonly property bool canUndo: leaving.length > 0
    property int undoTime: 120000
    property Timer leaveTimer: Timer {
        interval: root.undoTime
        onTriggered: root.commit()
    }
    // @p entries: of the column, {id, rows}. What was going goes at once
    function remove(entries) {
        commit();
        const known = {};
        // (a thing that is followed has another value every minute: that is no news)
        NgHistory.entries.forEach(e => known[e.id] = e.watch ? 0 : e.updated);
        leaving = entries.map(entry => ({
            id: entry.id || "", updated: known[entry.id] ?? 0,
            rows: entry.rows.filter(row => row && !row.isRunning).map(row => ({ key: row.key, when: row.when }))
        }));
        if (canUndo) {
            leaveTimer.restart();
        }
    }
    function undo() {
        leaveTimer.stop();
        leaving = [];
    }
    // (also when the column closes)
    function commit() {
        leaveTimer.stop();
        if (!canUndo) {
            return;
        }
        const going = leaving, ids = [], known = {};
        NgHistory.entries.forEach(e => known[e.id] = e.watch ? 0 : e.updated);
        gone = NgLook.dict(going.filter(one => one.id && known[one.id] === one.updated).map(one => [one.id, one.updated]));
        leaving = [];
        for (const one of going) {
            for (let i = count - 1; i >= 0; --i) {
                const row = at(i);
                if (row && one.rows.some(known => known.key === row.key && known.when === row.when)) {
                    close(row);
                }
            }
            // (told again meanwhile: that is news, and stays)
            if (one.id && known[one.id] === one.updated) {
                ids.push(one.id);
            }
        }
        if (ids.length > 0) {
            NgHistory.dismissAll(ids);
        }
    }
    readonly property var leavingIds: NgLook.dict(leaving.filter(one => one.id).map(one => [one.id, one.updated]))
    readonly property var leavingRows: NgLook.dict([].concat(...leaving.map(one => one.rows)).map(row => [row.key, row.when]))
    // (taken away for good, and the history has not answered yet)
    property var gone: ({})
    // @p entry of the history, or null, @p row of one that has none
    function isLeaving(entry, row): bool {
        const at = entry ? (entry.watch ? 0 : entry.updated) : 0;
        // (a thing that is followed is there still, ignored)
        return entry ? leavingIds[entry.id] === at || (gone[entry.id] === at && !entry.watch) : leavingRows[row.key] === row.when;
    }

    // --- what comes back

    // The words of a private one are here only as long as Plasma has its notification
    function ring() {
        if (!Globals.active || !NotificationManager.Server.valid || waking.running) {
            return;
        }
        for (const e of NgHistory.entries.filter(e => e.ring)) {
            let own = null;
            for (let i = 0; i < count; ++i) {
                const row = at(i);
                own = row && !row.returned && (e.keys ?? []).includes(row.key) ? row : own;
            }
            const name = e.appName || own?.applicationName || "";
            const title = e.watch ? ({ inotify: NgHistory.t("Programs that watch files", "Programmi che sorvegliano i file"), updates: NgHistory.t("Updates ready", "Aggiornamenti pronti"),
                    disk: NgHistory.t("Disk almost full", "Disco quasi pieno"), battery: NgHistory.t("Battery low", "Batteria bassa") })[e.watch]
                : own?.summary || e.title || (e.group === "chat" ? NgHistory.t("Message on %1", "Messaggio su %1").arg(name) : name) || NgHistory.t("Notification", "Notifica");
            NgHistory.ring(e.id, name, e.icon || own?.applicationIconName || "notifications", title, own?.plain || e.text || "");
        }
    }
    property Connections ringing: Connections {
        target: NgHistory
        function onChanged() {
            root.ring();
            Qt.callLater(root.number);
        }
    }
    // (at the login the rest of the desktop comes first)
    property Timer waking: Timer {
        interval: 4000
        running: true
        onTriggered: Qt.callLater(root.ring)
    }

    function close(row) {
        model.close(model.index(row.index, 0));
    }
    function invoke(row, name: string) {
        const after = row.resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close;
        if (name === "default") {
            model.invokeDefaultAction(model.index(row.index, 0), after);
        } else {
            model.invokeAction(model.index(row.index, 0), name, after);
        }
    }
    function reply(row, text: string) {
        model.reply(model.index(row.index, 0), text, row.resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close);
    }
    function suspend(row) {
        model.suspendJob(model.index(row.index, 0));
    }
    function resume(row) {
        model.resumeJob(model.index(row.index, 0));
    }
    function kill(row) {
        model.killJob(model.index(row.index, 0));
    }

    property NotificationManager.Notifications model: NotificationManager.Notifications {
        showNotifications: true
        showJobs: root.settings.jobsInNotifications
        showExpired: true
        showDismissed: true
        showAddedDuringInhibition: true
        ignoreBlacklistDuringInhibition: true
        blacklistedDesktopEntries: root.settings.historyBlacklistedApplications
        blacklistedNotifyRcNames: root.settings.historyBlacklistedServices
        groupMode: NotificationManager.Notifications.GroupDisabled
        sortMode: NotificationManager.Notifications.SortByDate
        urgencies: NotificationManager.Notifications.CriticalUrgency | NotificationManager.Notifications.NormalUrgency
            | (root.settings.lowPriorityHistory ? NotificationManager.Notifications.LowUrgency : 0)
    }

    // who closed it is known only here: what the user closes is not kept, what its program takes back is
    property Connections closing: Connections {
        target: NotificationManager.Server
        function onNotificationRemoved(id, reason) {
            if (reason === NotificationManager.Server.DismissedByUser) {
                NgHistory.closed(String(id));
            }
        }
    }

    property Connections quietness: Connections {
        target: Globals
        function onInhibitedChanged() {
            if (Globals.inhibited) {
                root.quietSince = Date.now();
            }
        }
    }

    property Instantiator rows: Instantiator {
        model: root.model
        onObjectAdded: {
            root.changed();
            Qt.callLater(Globals.settle);
        }
        onObjectRemoved: {
            root.changed();
            Qt.callLater(Globals.settle);
        }
        delegate: QtObject {
            id: row

            required property int index
            required property var model
            required property string notificationId
            required property int type
            required property string desktopEntry
            required property string notifyRcName
            required property string applicationName
            required property string applicationIconName
            required property string originName
            required property string summary
            required property string body
            required property var image
            required property string iconName
            required property list<url> urls
            required property date created
            required property date updated
            required property list<string> actionNames
            required property list<string> actionLabels
            required property bool hasDefaultAction
            required property string defaultActionLabel
            required property bool hasReplyAction
            required property string replyPlaceholderText
            required property bool resident
            required property int jobState
            required property int percentage
            required property int jobError
            required property bool suspendable
            required property bool killable
            required property QtObject jobDetails
            required property bool wasAddedDuringInhibition
            required property bool expired
            required property var hints
            readonly property bool isTransient: !!model.transient
            readonly property bool isJob: type === NotificationManager.Notifications.JobType
            readonly property bool isRunning: isJob && jobState !== NotificationManager.Notifications.JobStateStopped
            // (as Plasma's own "clear" sees it)
            readonly property bool isOver: isJob ? !isRunning : expired || wasAddedDuringInhibition
            // it waits for him: it does not go away by itself
            readonly property bool isPressing: !isJob && !isOver && model.urgency === NotificationManager.Notifications.CriticalUrgency
            readonly property bool isHushed: wasAddedDuringInhibition && when >= root.quietSince
            // the entry that this one says is back (see NgHistory.ring): it is not one itself
            readonly property string returned: String((hints ?? {})["x-ng-entry"] ?? "")
            // which of its events its program says it is
            readonly property string event: String((hints ?? {})["x-kde-eventId"] ?? "")
            // What sorts it and tells whether it is private, as an entry of the history has them (NgHistory.categoryOf, asksFirst)
            readonly property var facts: ({
                app: desktopEntry, rc: notifyRcName, event: event, appName: applicationName, hint: String(model.category ?? ""), group: group, isJob: isJob,
                site: originName.length > 0 && !notifyRcName.startsWith("kdeconnect"),
                private: !isJob && NgHistory.isPrivate(desktopEntry, String(model.category ?? ""), notifyRcName, originName, hasReplyAction, files.length > 0)
            })
            readonly property string program: NgHistory.programOf(desktopEntry, notifyRcName, applicationName)
            readonly property string category: {
                NgHistory.corrections;
                return NgHistory.categoryOf(facts);
            }
            // (jobs and notifications are numbered apart, both from 1)
            readonly property string key: NgHistory.session + (isJob ? ":job" : ":") + notificationId
            readonly property real when: (isNaN(updated) ? created : updated).getTime()
            readonly property list<url> files: isJob ? (jobDetails?.effectiveDestUrl && jobDetails.effectiveDestUrl.toString().length > 0 ? [jobDetails.effectiveDestUrl] : []) : urls
            readonly property string group: isJob ? "file" : NgHistory.groupOf(desktopEntry, String(model.category ?? ""), files.length > 0)
            // (a notification's text can be written in tags)
            readonly property string plain: body.replace(/<br\s*\/?>/g, " ").replace(/<[^>]*>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&").trim()

            onIsOverChanged: root.changed()
            onIsPressingChanged: root.changed()
            readonly property bool isRead: !!model.read
            onIsReadChanged: root.changed()
            onSummaryChanged: later()
            onBodyChanged: later()
            onUpdatedChanged: later()
            onJobStateChanged: later()
            onPercentageChanged: root.stepped(row)
            // how fast it went (nothing for what is not a job)
            readonly property NgTrack track: NgTrack {}
            readonly property Connections counting: Connections {
                target: row.isRunning ? row.jobDetails : null
                function onProcessedBytesChanged() {
                    row.counted();
                }
                function onSpeedChanged() {
                    row.counted();
                }
            }
            function counted() {
                track.put(Number(jobDetails.processedBytes), Number(jobDetails.totalBytes), Number(jobDetails.speed));
            }
            onActionNamesChanged: root.changed()
            onUrlsChanged: later()
            Component.onCompleted: later()

            function later() {
                root.changed();
                Qt.callLater(tell);
            }
            function tell() {
                // (what is only for the moment, and a job until it is done, are not history)
                if (isTransient || isRunning || (summary.length === 0 && !isJob)) {
                    return;
                }
                NgHistory.record({
                    key: key, group: group, app: desktopEntry, rc: notifyRcName, event: event,
                    appName: applicationName, icon: applicationIconName, title: (summary || applicationName).slice(0, 300),
                    text: isJob ? (jobError ? (jobDetails?.text ?? "") : "") : plain.slice(0, 2000),
                    urls: files.slice(0, 20).map(url => url.toString()), created: when, silent: wasAddedDuringInhibition, failed: isJob && jobError !== 0,
                    private: facts.private, hint: facts.hint, site: facts.site, bell: returned,
                    acts: actionNames.length > 0 || hasDefaultAction
                });
            }
        }
    }
}
