/*
    SPDX-FileCopyrightText: 2019 Kai Uwe Broulik <kde@privat.broulik.de>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

pragma ComponentBehavior: Bound
pragma Singleton
import QtQuick
import QtQuick.Window
import QtQml

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.clock
import org.kde.kirigami as Kirigami

import org.kde.notificationmanager as NotificationManager
import org.kde.taskmanager as TaskManager

import plasma.applet.org.morzilla.ngnotify as Notifications

import ".."

// This singleton object contains stuff shared between all notification plasmoids, namely:
// - Popup creation and placement
// - Do not disturb mode
QtObject {
    id: globals

    // Listened to by "ago" label in NotificationHeader to update all of them in unison
    signal timeChanged

    property bool inhibited: false

    onInhibitedChanged: {
        // Explicitly update server state before potentially sending a inhibition summary,
        // so it's not considered "added while inhibited" and shown in history unwanted.
        NotificationManager.Server.inhibited = inhibited;

        if (!inhibited) {
            // NG: (a window at full screen that goes ends it a moment before the column is in sight again)
            if (columnCovered) {
                summing.restart();
            } else {
                summary();
            }
        }

        var pa = pulseAudio.item;
        if (!pa) {
            return;
        }

        var stream = pa.notificationStream;
        if (!stream) {
            return;
        }

        if (inhibited) {
            // Only remember that we muted if previously not muted.
            if (!stream.muted) {
                notificationSettings.notificationSoundsInhibited = true;
                stream.mute();
            }
        } else {
            // Only unmute if we previously muted it.
            if (notificationSettings.notificationSoundsInhibited) {
                stream.unmute();
            }
            notificationSettings.notificationSoundsInhibited = false;
        }
        notificationSettings.save();
    }

    // NG: what came meanwhile, in one popup. What he has in front of him in the column needs none
    function summary() {
        for (const p of plasmoidItems.filter(p => p && p.columnInView)) {
            p.see();
        }
        const urgency = notificationSettings.lowPriorityHistory ? NotificationManager.Notifications.LowUrgency : NotificationManager.Notifications.NormalUrgency;
        popupNotificationsModel.showInhibitionSummary(urgency, notificationSettings.historyBlacklistedApplications, notificationSettings.historyBlacklistedServices);
    }
    property Timer summing: Timer {
        interval: 400
        onTriggered: if (!globals.inhibited) {
            globals.summary();
        }
    }

    // Some parts of the code rely on plasmoid and since we're in a singleton here
    // this is named "plasmoid"
    property var plasmoidItem: null
    property var plasmoid: null

    // all notification plasmoids
    property var plasmoidItems: []

    // NG: this object lives as long as the shell, the applet does not: without one it shows nothing, Plasma's own does
    readonly property bool active: plasmoidItem !== null

    // NG: a column is open: what arrives goes into it, without a popup. (Under a window at full screen it cannot be seen:
    // then what is critical comes as a popup all the same)
    property bool columnShown: false
    property bool columnCovered: false
    onColumnShownChanged: settle()
    onColumnCoveredChanged: Qt.callLater(positionPopups)
    // Which popups the column has: not all of them, the history can leave out what is of low priority or of an unknown sender.
    // (A notification comes into the popups and into the column one after the other: it is looked at when both had it)
    function settle() {
        const open = plasmoidItems.filter(p => p && p.columnShown);
        for (let i = 0; i < popupInstantiator.count; ++i) {
            const popup = popupInstantiator.objectAt(i);
            if (popup) {
                popup.landed = open.some(p => p.holds(popup.notificationId, popup.type === NotificationManager.Notifications.JobType));
                popup.settled = true;
            }
        }
        Qt.callLater(positionPopups);
    }
    property Connections ignoring: Connections {
        target: Notifications.NgHistory
        enabled: globals.columnShown
        function onChanged() {
            Qt.callLater(globals.settle);
        }
    }
    function rateColumns() {
        const open = plasmoidItems.filter(p => p && p.columnShown);
        columnCovered = open.length > 0 && open.every(p => p.columnCovered);
        columnShown = open.length > 0;
    }

    // NG: what is left of Plasma's own applet when it has already run in this shell (see cpp/stocknotifications.h): the same
    // object as this one, with its popups. It is quiet as long as ours is there, and then as it was
    readonly property QtObject stock: Notifications.StockNotifications.globals
    property Binding stockNotifications: Binding {
        target: globals.stock?.popupNotificationsModel ?? null
        property: "showNotifications"
        value: false
        when: globals.active && !!globals.stock
        restoreMode: Binding.RestoreBindingOrValue
    }
    property Binding stockJobs: Binding {
        target: globals.stock?.popupNotificationsModel ?? null
        property: "showJobs"
        value: false
        when: globals.active && !!globals.stock
        restoreMode: Binding.RestoreBindingOrValue
    }
    // Whoever begins to show the popups must show those that wait already too: a critical one stays until it is closed. But Plasma's
    // model, given its notifications late, does not see the ones that are there until its filter changes (seen in 6.8.4 with Qt 6.12):
    // so for an instant the filter lets nothing pass, and then what it did
    property bool waking: false
    property bool stockWaking: false
    onActiveChanged: Qt.callLater(wake)
    function wake() {
        if (active) {
            waking = true;
            waking = false;
        } else if (stock) {
            stockWaking = true;
            stockWaking = false;
        }
    }
    property Binding stockUrgencies: Binding {
        target: globals.stock?.popupNotificationsModel ?? null
        property: "urgencies"
        value: 0
        when: globals.stockWaking
        restoreMode: Binding.RestoreBindingOrValue
    }
    // (of two actions with one name the shortcut finds the older one)
    property Connections stockShortcuts: Connections {
        target: globals.active ? globals.stock?.shortcuts ?? null : null
        function onClearHistoryTriggered() {
            globals.plasmoidItem.clearNotificationHistoryAndShowOsd();
        }
    }

    property int popupLocation: {
        // if we are on mobile, we can ignore the settings totally and just
        // align it to top center
        if (Kirigami.Settings.isMobile) {
            return Qt.AlignTop | Qt.AlignHCenter;
        }

        switch (notificationSettings.popupPosition) {
        // Auto-determine location based on plasmoid location
        case NotificationManager.Settings.CloseToWidget:
            if (!plasmoid) {
                return Qt.AlignBottom | Qt.AlignRight; // just in case
            }

            var alignment = 0;
            // NOTE this is our "plasmoid" property from above, don't port this to Plasmoid attached property!
            if (plasmoid.location === PlasmaCore.Types.LeftEdge) {
                alignment |= Qt.AlignLeft;
            } else if (plasmoid.location === PlasmaCore.Types.RightEdge) {
                alignment |= Qt.AlignRight;
            // No horizontal alignment flag has it place it left or right depending on
            // which half of the *panel* the notification plasmoid is in
            }

            if (plasmoid.location === PlasmaCore.Types.TopEdge) {
                alignment |= Qt.AlignTop;
            } else if (plasmoid.location === PlasmaCore.Types.BottomEdge) {
                alignment |= Qt.AlignBottom;
            // No vertical alignment flag has it place it top or bottom edge depending on
            // which half of the *screen* the notification plasmoid is in
            }
            return alignment;

        case NotificationManager.Settings.TopLeft:
            return Qt.AlignTop | Qt.AlignLeft;
        case NotificationManager.Settings.TopCenter:
            return Qt.AlignTop | Qt.AlignHCenter;
        case NotificationManager.Settings.TopRight:
            return Qt.AlignTop | Qt.AlignRight;
        case NotificationManager.Settings.BottomLeft:
            return Qt.AlignBottom | Qt.AlignLeft;
        case NotificationManager.Settings.BottomCenter:
            return Qt.AlignBottom | Qt.AlignHCenter;
        case NotificationManager.Settings.BottomRight:
            return Qt.AlignBottom | Qt.AlignRight;
        }
    }

    readonly property rect screenRect: {
        if (!plasmoid) {
            return Qt.rect(0, 0, -1, -1);
        }

        const containment = plasmoid.containment;
        if (!containment) {
            return Qt.rect(0, 0, -1, -1);
        }
        // NOTE this is our "plasmoid" property from above, don't port this to Plasmoid attached property!
        let rect = Qt.rect(containment.screenGeometry.x + containment.availableScreenRect.x,
                           containment.screenGeometry.y + containment.availableScreenRect.y,
                           containment.availableScreenRect.width,
                           containment.availableScreenRect.height);

        // When no explicit screen corner is configured,
        // restrict notification popup position by horizontal panel width
        if (visualParent && notificationSettings.popupPosition === NotificationManager.Settings.CloseToWidget
            && plasmoid.formFactor === PlasmaCore.Types.Horizontal) {
            const visualParentWindow = visualParent.Window.window;
            if (visualParentWindow) {
                const left = Math.max(rect.left, visualParentWindow.x);
                const right = Math.min(rect.right, visualParentWindow.x + visualParentWindow.width);
                rect = Qt.rect(left, rect.y, right - left, rect.height);
            }
        }

        // NG: beside the column
        const breadth = plasmoidItem?.columnBreadth ?? 0;
        if (breadth > 0) {
            const screen = containment.screenGeometry;
            const left = plasmoidItem.columnOnLeft ? Math.max(rect.x, screen.x + breadth) : rect.x;
            const right = plasmoidItem.columnOnLeft ? rect.x + rect.width : Math.min(rect.x + rect.width, screen.x + screen.width - breadth);
            rect = Qt.rect(left, rect.y, right - left, rect.height);
        }

        return rect;
    }
    onScreenRectChanged: repositionTimer.start()

    readonly property Item visualParent: {
        if (!plasmoidItem) {
            return null;
        }
        // NOTE this is our "plasmoid" property from above, don't port this to Plasmoid attached property!
        return (plasmoid && plasmoid.systemTrayRepresentation)
            || plasmoidItem.compactRepresentationItem
            || plasmoidItem.fullRepresentationItem;
    }
    onVisualParentChanged: positionPopups()

    property QtObject obstructingDialog: null
    readonly property QtObject focusDialog: plasmoid ? plasmoid.focussedPlasmaDialog : null
    onFocusDialogChanged: {
        if (focusDialog && !(focusDialog instanceof NotificationPopup) && !(focusDialog instanceof Notifications.ColumnWindow)) {
            // keep around the last focusDialog so notifications don't jump around if there is an open but unfocused (eg pinned) Plasma dialog
            // and exclude NotificationPopups so that notifications don't jump down on close when the focusDialog becomes NotificationPopup
            obstructingDialog = focusDialog;
        }
        positionPopups()
    }
    onObstructingDialogChanged: repositionTimer.start()

    // The minimum width of the popup's content item, the Dialog itself adds some margins
    // Make it wider when on the top or the bottom center, since there's more horizontal
    // space available without looking weird
    // On mobile however we don't really want to have larger notifications
    property int popupWidth: (popupLocation & Qt.AlignHCenter) && !Kirigami.Settings.isMobile ? Kirigami.Units.gridUnit * 22 : Kirigami.Units.gridUnit * 18
    property int popupEdgeDistance: Kirigami.Units.gridUnit * 2
    // Reduce spacing between popups when centered so the stack doesn't intrude into the
    // view as much
    property int popupSpacing: (popupLocation & Qt.AlignHCenter) && !Kirigami.Settings.isMobile ? Kirigami.Units.smallSpacing : Kirigami.Units.gridUnit

    // How much vertical screen real estate the notification popups may consume
    readonly property real popupMaximumScreenFill: 0.8

    onPopupLocationChanged: Qt.callLater(positionPopups)

    Component.onCompleted: checkInhibition()

    function adopt(plasmoid) {
        if (globals.plasmoidItems.includes(plasmoid)) {
            return;
        }
        // this doesn't Q_EMIT a change, only in ratePlasmoids() it will detect the change
        globals.plasmoidItems.push(plasmoid);
        ratePlasmoids();
        rateColumns();
    }

    function forget(plasmoid) {
        // this doesn't Q_EMIT a change, only in ratePlasmoids() it will detect the change
        globals.plasmoidItems = globals.plasmoidItems.filter(p => p !== plasmoid);
        ratePlasmoids();
        rateColumns();
    }

    // Sorts plasmoids based on a heuristic to find a suitable plasmoid to follow when placing popups
    function ratePlasmoids() {
        var plasmoidScore = function(plasmoidItem) {
            if (!plasmoidItem || !plasmoidItem.plasmoid) {
                return 0;
            }

            const plasmoid = plasmoidItem.plasmoid;
            var score = 0;

            // Prefer plasmoids in a panel, prefer horizontal panels over vertical ones
            // right over left and bottom over top: they need to have all different scores
            // even if we wouldn't have a clear preference between ie top and bottom,
            // in order to have a stable sorting algorithm
            // NOTE this is our "plasmoid" property from above, don't port this to Plasmoid attached property!
            switch (plasmoid.location) {
            case PlasmaCore.Types.LeftEdge:
                score += 1;
                break;
            case PlasmaCore.Types.RightEdge:
                score += 2;
                break;
            case PlasmaCore.Types.TopEdge:
                score += 3;
                break;
            case PlasmaCore.Types.BottomEdge:
                score += 4;
            }

            // Prefer iconified plasmoids
            if (!plasmoidItem.expanded) {
                ++score;
            }

            // Prefer plasmoids on primary screen
            if (plasmoid && plasmoid.containment.screen === 0) {
                ++score;
            }

            return score;
        }

        var newPlasmoidItems = plasmoidItems;
        newPlasmoidItems.sort(function (a, b) {
            var scoreA = plasmoidScore(a);
            var scoreB = plasmoidScore(b);
            // Sort descending by score
            if (scoreA < scoreB) {
                return 1;
            } else if (scoreA > scoreB) {
                return -1;
            } else {
                return 0;
            }
        });
        globals.plasmoidItems = newPlasmoidItems;
        if (newPlasmoidItems.length === 0) {
            globals.plasmoidItem = null;
            globals.plasmoid = null;
            return;
        }
        globals.plasmoidItem = newPlasmoidItems[0];
        globals.plasmoid = globals.plasmoidItem.plasmoid;
    }

    function checkInhibition() {
        globals.inhibited = Qt.binding(function() {
            var inhibited = false;

            if (!NotificationManager.Server.valid) {
                return false;
            }

            var inhibitedUntil = notificationSettings.notificationsInhibitedUntil;
            if (!isNaN(inhibitedUntil.getTime())) {
                inhibited |= (Date.now() < inhibitedUntil.getTime());
            }

            if (notificationSettings.notificationsInhibitedByApplication) {
                inhibited |= true;
            }

            if (notificationSettings.inhibitNotificationsWhenFullscreen) {
                inhibited |= notificationSettings.fullscreenFocused;
            }

            if (notificationSettings.inhibitNotificationsWhenScreensMirrored) {
                inhibited |= notificationSettings.screensMirrored;
            }

            return inhibited;
        });
    }

    function revokeInhibitions() {
        notificationSettings.notificationsInhibitedUntil = undefined;
        notificationSettings.revokeApplicationInhibitions();
        notificationSettings.fullscreenFocused = false;
        // overrules current mirrored screen setup, updates again when screen configuration changes
        notificationSettings.screensMirrored = false;

        notificationSettings.save();
    }

    function rectIntersect(rect1 /*dialog*/, rect2 /*popup*/) {
        return rect1.x < rect2.x + rect2.width
                && rect2.x < rect1.x + rect1.width
                && rect1.y < rect2.y + rect2.height
                && rect2.y < rect1.y + rect1.height;
    }

    // NG: the list can be as high as the screen: what has no room over it or under it goes at its side
    function besideDialog(popup, screenRect) {
        const left = obstructingDialog.x - popup.width - popupEdgeDistance;
        const right = obstructingDialog.x + obstructingDialog.width + popupEdgeDistance;
        return left >= screenRect.x ? left : right + popup.width <= screenRect.x + screenRect.width ? right : popup.x;
    }

    function positionPopups() {
        if (!plasmoid) {
            return;
        }

        const screenRect = globals.screenRect;
        if (screenRect.width <= 0 || screenRect.height <= 0) {
            return;
        }
        if (!globals.visualParent) {
            return;
        }

        let effectivePopupLocation = popupLocation;

        const visualParent = globals.visualParent;
        const visualParentWindow = visualParent.Window.window;

        // When no horizontal alignment is specified, place it depending on which half of the *panel*
        // the notification plasmoid is in
        if (visualParentWindow) {
            if (!(effectivePopupLocation & (Qt.AlignLeft | Qt.AlignHCenter | Qt.AlignRight))) {
                const iconHCenter = visualParent.mapToItem(null /*mapToScene*/, 0, 0).x + visualParent.width / 2;

                if (iconHCenter < visualParentWindow.width / 2) {
                    effectivePopupLocation |= Qt.AlignLeft;
                } else {
                    effectivePopupLocation |= Qt.AlignRight;
                }
            }
        }

        // When no vertical alignment is specified, place it depending on which half of the *screen*
        // the notification plasmoid is in
        if (!(effectivePopupLocation & (Qt.AlignTop | Qt.AlignBottom))) {
            const screenVCenter = screenRect.y + screenRect.height / 2;
            const iconVCenter = visualParent.mapToGlobal(0, visualParent.height / 2).y;

            if (iconVCenter < screenVCenter) {
                effectivePopupLocation |= Qt.AlignTop;
            } else {
                effectivePopupLocation |= Qt.AlignBottom;
            }
        }

        let y = screenRect.y;
        if (effectivePopupLocation & Qt.AlignBottom) {
            y += screenRect.height - popupEdgeDistance;
        } else {
            y += popupEdgeDistance;
        }

        let shown = 0;
        for (var i = 0; i < popupInstantiator.count; ++i) {
            let popup = popupInstantiator.objectAt(i);
            if (!popup) {
                continue;
            }
            // NG: it is in the column
            if (popup.held) {
                popup.visible = false;
                continue;
            }

            const leftMostX = screenRect.x + popupEdgeDistance;
            const rightMostX = screenRect.x + screenRect.width - popupEdgeDistance - popup.width;

            // If available screen rect is narrower than the popup, center it in the available rect
            if (screenRect.width < popup.width || effectivePopupLocation & Qt.AlignHCenter) {
                popup.x = screenRect.x + (screenRect.width - popup.width) / 2
            } else if (effectivePopupLocation & Qt.AlignLeft) {
                popup.x = leftMostX;
            } else if (effectivePopupLocation & Qt.AlignRight) {
                popup.x = rightMostX;
            }

            if (effectivePopupLocation & Qt.AlignTop) {
                // We want to calculate the new position based on its original target position to avoid positioning it and then
                // positioning it again, hence the temporary Qt.rect with explicit "y" and not just the popup as a whole
                if (obstructingDialog && obstructingDialog.visible
                        && rectIntersect(obstructingDialog, Qt.rect(popup.x, y, popup.width, popup.height))) {
                    const under = obstructingDialog.y + obstructingDialog.height + popupEdgeDistance;
                    if (under + popup.height <= screenRect.y + screenRect.height) {
                        y = under;
                    } else {
                        popup.x = besideDialog(popup, screenRect);
                    }
                }
                popup.y = y;
                // If the popup isn't ready yet, ignore its occupied space for now.
                // We'll reposition everything in onHeightChanged eventually.
                y += popup.height + (popup.height > 0 ? popupSpacing : 0);
            } else {
                y -= popup.height;
                if (obstructingDialog && obstructingDialog.visible
                        && rectIntersect(obstructingDialog, Qt.rect(popup.x, y, popup.width, popup.height))) {
                    const over = obstructingDialog.y - popup.height - popupEdgeDistance;
                    if (over >= screenRect.y) {
                        y = over;
                    } else {
                        popup.x = besideDialog(popup, screenRect);
                    }
                }
                popup.y = y;
                if (popup.height > 0) {
                    y -= popupSpacing;
                }
            }

            // don't let notifications take more than popupMaximumScreenFill of the screen
            var visible = true;
            if (shown > 0) { // however always show at least one popup
                if (effectivePopupLocation & Qt.AlignTop) {
                    visible = (popup.y + popup.height < screenRect.y + (screenRect.height * popupMaximumScreenFill));
                } else {
                    visible = (popup.y > screenRect.y + (screenRect.height * (1 - popupMaximumScreenFill)));
                }
            }

            popup.visible = visible;
            ++shown;
        }
    }

    property NotificationManager.Notifications popupNotificationsModel: NotificationManager.Notifications {
        limit: plasmoid ? (Math.ceil(globals.screenRect.height / (Kirigami.Units.gridUnit * 4))) : 0
        showNotifications: globals.active
        showExpired: false
        showDismissed: false
        showAddedDuringInhibition: false
        blacklistedDesktopEntries: globals.notificationSettings.popupBlacklistedApplications
        blacklistedNotifyRcNames: globals.notificationSettings.popupBlacklistedServices
        whitelistedDesktopEntries: globals.inhibited ? globals.notificationSettings.doNotDisturbPopupWhitelistedApplications : []
        whitelistedNotifyRcNames: globals.inhibited ? globals.notificationSettings.doNotDisturbPopupWhitelistedServices : []
        showJobs: globals.active && globals.notificationSettings.jobsInNotifications
        sortMode: NotificationManager.Notifications.SortByTypeAndUrgency
        sortOrder: Qt.AscendingOrder
        groupMode: NotificationManager.Notifications.GroupDisabled
        window: globals.visualParent ? globals.visualParent.Window.window : null
        urgencies: {
            var urgencies = 0;
            if (globals.waking) {
                return urgencies;
            }

            // Critical always except in do not disturb mode when disabled in settings
            if (!globals.inhibited || globals.notificationSettings.criticalPopupsInDoNotDisturbMode) {
                urgencies |= NotificationManager.Notifications.CriticalUrgency;
            }

            // Normal only when not in do not disturb mode
            if (!globals.inhibited) {
                urgencies |= NotificationManager.Notifications.NormalUrgency;
            }

            // Low only when enabled in settings and not in do not disturb mode
            if (!globals.inhibited && globals.notificationSettings.lowPriorityPopups) {
                urgencies |=NotificationManager.Notifications.LowUrgency;
            }

            return urgencies;
        }
    }

    // NG: the jobs minimised out of their popup, told on the session bus for the windows and the panel that show them
    // (NgJobBridge): one entry each, {id, app, appName, summary, percent, paused, suspendable, killable, file, dest,
    // files, totalFiles, bytes, totalBytes, speed}. A job done comes back as a popup by itself, and leaves the list.
    property NotificationManager.Notifications ngJobsModel: NotificationManager.Notifications {
        showNotifications: false
        showJobs: globals.active
        showExpired: true
        showDismissed: true
        showAddedDuringInhibition: true
        groupMode: NotificationManager.Notifications.GroupDisabled
        sortMode: NotificationManager.Notifications.SortByDate
        sortOrder: Qt.AscendingOrder
    }

    property Instantiator ngJobRows: Instantiator {
        model: globals.ngJobsModel
        delegate: QtObject {
            required property int index
            required property var model
            required property string notificationId
            required property bool dismissed
            required property int jobState
            required property int percentage
            required property string summary
            required property string desktopEntry
            required property string applicationName
            required property QtObject jobDetails
            required property bool suspendable
            required property bool killable
            onDismissedChanged: globals.ngPublish()
            onJobStateChanged: globals.ngPublish()
        }
        onObjectAdded: globals.ngPublish()
        onObjectRemoved: globals.ngPublish()
    }

    property Timer ngPublishTimer: Timer {
        interval: 1000
        repeat: true
        running: globals.ngJobRows.count > 0
        onTriggered: globals.ngPublish()
    }

    function ngRow(id) {
        for (let i = 0; i < ngJobRows.count; ++i) {
            const row = ngJobRows.objectAt(i);
            if (row && row.notificationId === id) {
                return row;
            }
        }
        return null;
    }

    function ngPublish() {
        const list = [];
        for (let i = 0; i < ngJobRows.count; ++i) {
            const row = ngJobRows.objectAt(i);
            if (!row || !row.dismissed || row.jobState === NotificationManager.Notifications.JobStateStopped) {
                continue;
            }
            const d = row.jobDetails;
            list.push({
                id: row.notificationId,
                app: row.desktopEntry,
                appName: row.applicationName,
                summary: row.summary,
                percent: row.percentage,
                paused: row.jobState === NotificationManager.Notifications.JobStateSuspended,
                suspendable: !!row.suspendable,
                killable: !!row.killable,
                file: d ? (d.descriptionValue1 || "") : "",
                dest: d && d.destUrl ? d.destUrl.toString() : "",
                files: d ? Number(d.processedFiles) : 0,
                totalFiles: d ? Number(d.totalFiles) : 0,
                bytes: d ? Number(d.processedBytes) : 0,
                totalBytes: d ? Number(d.totalBytes) : 0,
                speed: d ? Number(d.speed) : 0
            });
        }
        Notifications.NgJobBridge.setJobs(JSON.stringify(list));
    }

    property Connections ngBridgeConnections: Connections {
        target: Notifications.NgJobBridge
        function onRestoreRequested(id) {
            const row = globals.ngRow(id);
            if (row) {
                row.model.dismissed = false;
            }
        }
        function onMinimizeRequested(id) {
            for (let i = 0; i < globals.ngJobRows.count; ++i) {
                const row = globals.ngJobRows.objectAt(i);
                if (row && (id === "" ? row.jobState !== NotificationManager.Notifications.JobStateStopped : row.notificationId === id)) {
                    row.model.dismissed = true;
                }
            }
        }
        function onSuspendRequested(id) {
            const row = globals.ngRow(id);
            if (row) {
                globals.ngJobsModel.suspendJob(globals.ngJobsModel.index(row.index, 0));
            }
        }
        function onResumeRequested(id) {
            const row = globals.ngRow(id);
            if (row) {
                globals.ngJobsModel.resumeJob(globals.ngJobsModel.index(row.index, 0));
            }
        }
        function onCancelRequested(id) {
            const row = globals.ngRow(id);
            if (row) {
                globals.ngJobsModel.killJob(globals.ngJobsModel.index(row.index, 0));
            }
        }
    }

    property NotificationManager.Settings notificationSettings: NotificationManager.Settings {
        onNotificationsInhibitedUntilChanged: globals.checkInhibition()
    }

    property TaskManager.TasksModel tasksModel: TaskManager.TasksModel {
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
    }

    // This periodically checks whether do not disturb mode timed out and updates the "minutes ago" labels
    property Clock clockSource: Clock {
        onDateTimeChanged: {
            globals.checkInhibition();
            globals.timeChanged();
        }
    }

    property Instantiator popupInstantiator: Instantiator {
        model: globals.popupNotificationsModel
        delegate: NotificationPopup {
            id: popup

            required property int index
            required property var model

            required property string notificationId
            required property bool hasDefaultAction
            required property list<string> actionLabels
            required property string configureActionLabel
            required property bool hasReplyAction
            required property int urgency
            required property int timeout
            required property list<url> urls
            required property int type
            required property int jobState
            required property string applicationName
            required property string applicationIconName
            required property string originName
            required property date updated
            required property date created
            required property bool configurable
            required property bool dismissable
            required property bool closable
            required property string summary
            required property string body
            required property string accessibleDescription
            required property var image
            required property var iconName
            required property int percentage
            required property int jobError
            required property bool suspendable
            required property bool killable
            required property QtObject jobDetails
            required property list<string> actionNames
            required property string replyActionLabel
            required property string replyPlaceholderText
            required property string replySubmitButtonText
            required property string replySubmitButtonIconName
            required property bool resident
            required property string notifyRcName
            required property string desktopEntry

            readonly property bool isTransient: model.transient // "transient" is a reserved keyword, cannot declare it as required property
            readonly property bool hasSomeActions: hasDefaultAction || (actionLabels).length > 0 || (configureActionLabel).length > 0 || hasReplyAction

            // NG: the column is open and has it. What was seen there does not come up again when it closes, unless it changes;
            // a job that goes on does, as it would have without the column
            readonly property bool goesOn: type === NotificationManager.Notifications.JobType && jobState !== NotificationManager.Notifications.JobStateStopped
            property bool taken: false
            // (see settle: whether it was looked at, and whether the column has it)
            property bool settled: false
            property bool landed: false
            readonly property bool inSight: globals.columnShown && !globals.columnCovered && landed && !goesOn
            readonly property bool held: hushed || (globals.columnShown ? !settled || (landed && !(globals.columnCovered && isCritical && !taken)) : taken)
            onInSightChanged: if (inSight) {
                taken = true;
            }
            onUpdatedChanged: if (!globals.columnShown) {
                taken = false;
            }
            onHeldChanged: Qt.callLater(globals.positionPopups)

            // NG: its program is silenced for a while (NgHistory.silence): it goes into the history without a popup, as if its time were
            // over, so that nothing comes up when the silence ends. What is critical, jobs, and what he asked to be reminded of do come
            readonly property bool hushed: {
                Notifications.NgHistory.silenced;
                return type === NotificationManager.Notifications.NotificationType && urgency !== NotificationManager.Notifications.CriticalUrgency
                    && !(model.hints ?? {})["x-ng-entry"]
                    && Notifications.NgHistory.isSilenced(Notifications.NgHistory.programOf(desktopEntry, notifyRcName, applicationName));
            }
            onHushedChanged: Qt.callLater(hush)
            function hush() {
                if (hushed) {
                    popup.expired();
                }
            }
            // (its time goes on as if it were on the screen)
            property Timer heldTimer: Timer {
                interval: Math.max(1, popup.effectiveTimeout)
                running: popup.held && !popup.hushed && popup.taken && popup.effectiveTimeout > 0
                onTriggered: popup.expired()
            }

            // NG: a job is a window to watch, not a line to read and forget: wider, its text and band larger (L1)
            popupWidth: type === NotificationManager.Notifications.JobType ? Kirigami.Units.gridUnit * 28 : globals.popupWidth
            showPopupTimeout: globals.notificationSettings.showPopupTimeout

            isCritical: urgency === NotificationManager.Notifications.CriticalUrgency || (urgency === NotificationManager.Notifications.NormalUrgency && !globals.notificationSettings.inhibitNotificationsWhenFullscreen)

            modelTimeout: timeout
            // Increase default timeout for notifications with a URL so you have enough time
            // to interact with the thumbnail or bring the window to the front where you want to drag it into
            defaultTimeout: globals.notificationSettings.popupTimeout + (urls && urls.length > 0 ? 5000 : 0)
            // When configured to not keep jobs open permanently, we autodismiss them after the standard timeout
            dismissTimeout: !globals.notificationSettings.permanentJobPopups
                            && type === NotificationManager.Notifications.JobType
                            && jobState !== NotificationManager.Notifications.JobStateStopped
                            ? defaultTimeout : 0

            modelInterface {
                index: popup.index

                notificationType: popup.type

                applicationName: popup.applicationName
                applicationIconSource: popup.applicationIconName
                originName: popup.originName

                time: isNaN(popup.updated) ? popup.created : popup.updated

                configurable: popup.configurable
                // For running jobs instead of offering a "close" button that might lead the user to
                // think that will cancel the job, we offer a "dismiss" button that hides it in the history
                dismissable: popup.dismissable
                // TODO would be nice to be able to "pin" jobs when they autohide
                    && globals.notificationSettings.permanentJobPopups
                closable: popup.closable

                summary: popup.summary
                body: popup.body
                accessibleDescription: popup.accessibleDescription
                icon: popup.image || popup.iconName
                hasDefaultAction: popup.hasDefaultAction

                urls: popup.urls
                urgency: popup.urgency

                jobState: popup.jobState
                percentage: popup.percentage
                jobError: popup.jobError
                suspendable: !!popup.suspendable
                killable: !!popup.killable
                jobDetails: popup.jobDetails

                configureActionLabel: popup.configureActionLabel
                actionNames: popup.actionNames
                actionLabels: popup.actionLabels

                hasReplyAction: popup.hasReplyAction
                replyActionLabel: popup.replyActionLabel
                replyPlaceholderText: popup.replyPlaceholderText
                replySubmitButtonText: popup.replySubmitButtonText
                replySubmitButtonIconName: popup.replySubmitButtonIconName

                // explicit close, even when resident
                onCloseClicked: {
                    // NG: what he closes is not kept (the server says so by itself, a portal does not; twice does no harm)
                    if (popup.type === NotificationManager.Notifications.NotificationType) {
                        Notifications.NgHistory.closed(popup.notificationId);
                    }
                    globals.popupNotificationsModel.close(globals.popupNotificationsModel.index(index, 0));
                }
                onDismissClicked: model.dismissed = true
                onConfigureClicked: globals.popupNotificationsModel.configure(globals.popupNotificationsModel.index(index, 0))
                onDefaultActionInvoked: {
                    // NG: it says that something put off is back (NgHistory.ring): the column has it
                    if (model.hints?.["x-ng-entry"]) {
                        const back = model.hints["x-ng-entry"];
                        globals.popupNotificationsModel.close(globals.popupNotificationsModel.index(index, 0));
                        Notifications.NgHistory.returned(back);
                        return;
                    }
                    if (defaultActionFallbackWindowIdx) {
                        if (!defaultActionFallbackWindowIdx.valid) {
                            console.warn("Failed fallback notification activation as window no longer exists");
                            return;
                        }

                        // When it's a group, activate the window highest in stacking order (presumably last used)
                        if (globals.tasksModel.data(defaultActionFallbackWindowIdx, TaskManager.AbstractTasksModel.IsGroupParent)) {
                            let highestStacking = -1;
                            let highestIdx = undefined;

                            for (let i = 0; i < globals.tasksModel.rowCount(defaultActionFallbackWindowIdx); ++i) {
                                const idx = globals.tasksModel.index(i, 0, defaultActionFallbackWindowIdx);

                                const stacking = globals.tasksModel.data(idx, TaskManager.AbstractTasksModel.StackingOrder);

                                if (stacking > highestStacking) {
                                    highestStacking = stacking;
                                    highestIdx = globals.tasksModel.makePersistentModelIndex(defaultActionFallbackWindowIdx.row, i);
                                }
                            }

                            if (highestIdx && highestIdx.valid) {
                                globals.tasksModel.requestActivate(highestIdx);
                                if (!resident) {
                                    globals.popupNotificationsModel.close(globals.popupNotificationsModel.index(index, 0))
                                }

                            }
                            return;
                        }

                        globals.tasksModel.requestActivate(defaultActionFallbackWindowIdx);
                        if (!resident) {
                            globals.popupNotificationsModel.close(globals.popupNotificationsModel.index(index, 0))
                        }
                        return;
                    }

                    const behavior = resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close;
                    globals.popupNotificationsModel.invokeDefaultAction(globals.popupNotificationsModel.index(index, 0), behavior)
                }
                onActionInvoked: actionName => {
                    const behavior = resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close;
                    globals.popupNotificationsModel.invokeAction(globals.popupNotificationsModel.index(index, 0), actionName, behavior)
                }
                onReplied: text => {
                    const behavior = resident ? NotificationManager.Notifications.None : NotificationManager.Notifications.Close;
                    globals.popupNotificationsModel.reply(globals.popupNotificationsModel.index(index, 0), text, behavior);
                }
                onOpenUrl: url => {
                    Qt.openUrlExternally(url);
                    // Client isn't informed of this action, so we always hide the popup
                    if (resident) {
                        model.expired = true;
                    } else {
                        globals.popupNotificationsModel.close(globals.popupNotificationsModel.index(index, 0))
                    }
                }
                onFileActionInvoked: action => {
                    if (!resident
                        || (action.objectName === "movetotrash" || action.objectName === "deletefile")) {
                        globals.popupNotificationsModel.close(globals.popupNotificationsModel.index(index, 0));
                    } else {
                        model.expired = true;
                    }
                }
                onForceActiveFocusRequested: {
                    // NOTE this is our "plasmoid" property from above, don't port this to Plasmoid attached property!
                    globals.plasmoid.forceActivateWindow(popup);
                }

                onSuspendJobClicked: globals.popupNotificationsModel.suspendJob(globals.popupNotificationsModel.index(index, 0))
                onResumeJobClicked: globals.popupNotificationsModel.resumeJob(globals.popupNotificationsModel.index(index, 0))
                onKillJobClicked: globals.popupNotificationsModel.killJob(globals.popupNotificationsModel.index(index, 0))
            }

            onHoverEntered: model.read = true
            onExpired: {
                if (resident || (hasSomeActions && !isTransient)) {
                    // When resident, only mark it as expired so the popup disappears
                    // but don't actually invalidate the notification.
                    // Also don't invalidate if the popup has any actions,
                    // so it remains usable in history, except when explicitly transient.
                    model.expired = true;
                } else {
                    globals.popupNotificationsModel.expire(globals.popupNotificationsModel.index(index, 0))
                }
            }
            // popup width is fixed
            onHeightChanged: globals.positionPopups()

            Component.onCompleted: {
                popup.taken = popup.inSight;
                if (globals.inhibited) {
                    model.wasAddedDuringInhibition = false; // Don't count already shown notifications
                }

                if (type === NotificationManager.Notifications.NotificationType && desktopEntry) {
                    // Register apps that were seen spawning a popup so they can be configured later
                    // Apps with notifyrc can already be configured anyway
                    if (!notifyRcName) {
                        globals.notificationSettings.registerKnownApplication(desktopEntry);
                        globals.notificationSettings.save();
                    }

                    // If there is no default action, check if there is a window we could activate instead
                    if (!popup.hasDefaultAction) {
                        for (let i = 0; i < globals.tasksModel.rowCount(); ++i) {
                            const idx = globals.tasksModel.index(i, 0);

                            const appId = globals.tasksModel.data(idx, TaskManager.AbstractTasksModel.AppId);
                            if (appId === desktopEntry + ".desktop") {
                                // Takes a row number, not a QModelIndex
                                defaultActionFallbackWindowIdx = globals.tasksModel.makePersistentModelIndex(i);
                                model.hasDefaultAction = true;
                                break;
                            }
                        }
                    }
                }

                // Tell the model that we're handling the timeout now
                globals.popupNotificationsModel.stopTimeout(globals.popupNotificationsModel.index(index, 0));
            }
        }
        onObjectAdded: (index, object) => {
            globals.positionPopups();
            object.visible = object.visible || !object.held;
            Qt.callLater(globals.settle);
            if (object.hushed) {
                Qt.callLater(object.hush);
                return;
            }
            globals.popupNotificationsModel.playSoundHint(globals.popupNotificationsModel.index(index, 0));
        }
        onObjectRemoved: (index, object) => {
            var notificationId = object.notificationId
            // Popup might have been destroyed because of a filter change, tell the model to do the timeout work for us again
            // cannot use QModelIndex here as the model row is already gone
            globals.popupNotificationsModel.startTimeout(notificationId);

            globals.repositionTimer.start();
        }
    }

    // TODO use pulseaudio-qt for this once it becomes a framework
    property Loader pulseAudio: Loader {
        source: "PulseAudio.qml"
    }

    // Normally popups are repositioned through Qt.callLater but in case of e.g. screen geometry changes we want to compress that
    property Timer repositionTimer: Timer {
        interval: 250
        onTriggered: globals.positionPopups()
    }

    // Tracks the visual parent's window since mapToItem cannot signal
    // so that when user resizes panel we reposition the popups live
    property Connections visualParentWindowConnections: Connections {
        target: globals.visualParent ? globals.visualParent.Window.window : null
        function onXChanged() {
            globals.repositionTimer.start();
        }
        function onYChanged() {
            globals.repositionTimer.start();
        }
        function onWidthChanged() {
            globals.repositionTimer.start();
        }
        function onHeightChanged() {
            globals.repositionTimer.start();
        }
    }
    // Tracks movement, size and visibility of obstructingDialog, if any
    property Connections obstructingDialogConnections: Connections {
        target: globals.obstructingDialog
        function onVisibleChanged() {
            globals.repositionTimer.start();
        }
        function onXChanged() {
            globals.repositionTimer.start();
        }
        function onYChanged() {
            globals.repositionTimer.start();
        }
        function onWidthChanged() {
            globals.repositionTimer.start();
        }
        function onHeightChanged() {
            globals.repositionTimer.start();
        }
    }

    function toggleDoNotDisturbMode() {
        var oldInhibited = globals.inhibited;
        if (oldInhibited) {
            globals.revokeInhibitions();
        } else {
            // Effectively "in a year" is "until turned off"
            var d = new Date();
            d.setFullYear(d.getFullYear() + 1);
            notificationSettings.notificationsInhibitedUntil = d;
            notificationSettings.save();
        }

        checkInhibition();

        if (globals.inhibited !== oldInhibited) {
            shortcuts?.showDoNotDisturbOsd(globals.inhibited);
        }
    }

    // NG: (without an applet of ours the keys are Plasma's again)
    readonly property QtObject shortcuts: ngShortcuts.object
    property Instantiator ngShortcuts: Instantiator {
        active: globals.active
        delegate: Notifications.GlobalShortcuts {
            onToggleDoNotDisturbTriggered: globals.toggleDoNotDisturbMode()
            onClearHistoryTriggered: globals.plasmoidItem.clearNotificationHistoryAndShowOsd()
        }
    }
}
