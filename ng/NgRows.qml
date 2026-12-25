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
    // the kind that the column shows alone, and what came meanwhile that is not in it (by its key): not seen, whatever was seen since
    property string only
    property var missed: ({})
    onMissedChanged: Qt.callLater(number)
    property int fresh: 0
    // critical ones that nobody closed
    property int pressing: 0
    onChanged: Qt.callLater(number)
    onLastReadChanged: Qt.callLater(number)
    function number() {
        let come = 0, wait = 0;
        for (let i = 0; i < count; ++i) {
            const row = at(i);
            if (row && !row.isJob && !(row.isTransient && row.notifyRcName === "libnotificationmanager")) {
                come += row.isOver && !row.isRead && (row.when > lastRead.getTime() || row.key in missed) ? 1 : 0;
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
        return (!only || row.group === only || row.isPressing || row.isRunning) && (row.isJob || row.summary.length > 0) && !(row.isTransient && row.notifyRcName === "libnotificationmanager")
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
        any = any || entries.some(e => ["past", "solved", "untilRestart"].includes(e.state) && !stay.some(row => (e.keys ?? []).includes(row.key)));
        NgHistory.clear();
        for (const row of stay.reverse()) {
            row.tell();
        }
        return any;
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
            // which of its events its program says it is
            readonly property string event: String((hints ?? {})["x-kde-eventId"] ?? "")
            readonly property bool isJob: type === NotificationManager.Notifications.JobType
            readonly property bool isRunning: isJob && jobState !== NotificationManager.Notifications.JobStateStopped
            // (as Plasma's own "clear" sees it)
            readonly property bool isOver: isJob ? !isRunning : expired || wasAddedDuringInhibition
            // it waits for him: it does not go away by itself
            readonly property bool isPressing: !isJob && !isOver && model.urgency === NotificationManager.Notifications.CriticalUrgency
            readonly property bool isHushed: wasAddedDuringInhibition && when >= root.quietSince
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
                    private: !isJob && NgHistory.isPrivate(desktopEntry, String(model.category ?? ""), notifyRcName, originName, hasReplyAction, files.length > 0),
                    acts: actionNames.length > 0 || hasDefaultAction
                });
            }
        }
    }
}
