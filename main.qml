/*
    SPDX-FileCopyrightText: 2018-2019 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQml

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

import org.kde.coreaddons as KCoreAddons
import org.kde.config as KConfig

import org.kde.notificationmanager as NotificationManager
import org.kde.taskmanager as TaskManager

import plasma.applet.org.morzilla.ngnotify as Notifications

// Notify NG, an applet of its own: a bell in the panel (NgBell), which opens a column at the side of the screen (ColumnWindow,
// ng/NgSheet.qml). The popups and "do not disturb" are in global/Globals.qml, one for all the panels.

PlasmoidItem {
    id: root

    // (the texts that were Plasma's have their translation there)
    readonly property string domain: "plasma_applet_org.kde.plasma.notifications"
    function t(english: string, italian: string): string {
        return Notifications.NgHistory.t(english, italian);
    }

    readonly property int unreadCount: columnShown && !columnCovered ? 0 : ngRows.fresh
    readonly property bool inhibitedOrBroken: Notifications.Globals.inhibited || !NotificationManager.Server.valid

    // NG: something the history follows still waits for him (see ng/NgColumn.qml)
    readonly property var ngEntries: Notifications.NgHistory.entries
    readonly property bool ngOpen: ngRows.pressing > 0 || ngEntries.some(entry => entry.state === "open")

    // There is no popup of Plasma's: the bell is all that is in the panel
    preferredRepresentation: fullRepresentation
    activationTogglesExpanded: false
    fullRepresentation: NgBell {
        count: root.unreadCount
        waiting: root.ngOpen
        jobs: historyModel.activeJobsCount
        percentage: historyModel.jobsPercentage
        hushed: root.inhibitedOrBroken
        open: root.columnShown
        spoken: [root.t("Notifications", "Notifiche"), root.unreadCount > 0 ? root.t("%1 new", root.unreadCount === 1 ? "%1 nuova" : "%1 nuove").arg(root.unreadCount) : "",
            root.ngOpen ? root.t("something to look at", "qualcosa da vedere") : "", Notifications.Globals.inhibited ? root.t("do not disturb is on", "non disturbare è acceso") : ""].filter(Boolean).join(", ")
        title: root.toolTipMainText
        details: root.toolTipSubText
        onToggled: keyed => root.toggleColumn(keyed)
        // (asked for by the window of the column: where the panel is)
        readonly property var panelWindow: Window.window
        onPanelWindowChanged: column.panel = panelWindow
        Component.onCompleted: column.panel = panelWindow
    }

    Plasmoid.status: historyModel.activeJobsCount > 0 || root.unreadCount > 0 || root.ngOpen || Notifications.Globals.inhibited
        ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    Plasmoid.icon: root.inhibitedOrBroken ? "notifications-disabled-symbolic" : root.unreadCount > 0 ? "notification-active-symbolic" : "notification-inactive-symbolic"
    // (the shortcut of the applet)
    Plasmoid.onActivated: {
        // (open beside the windows, and the keyboard is in one of them: it comes in)
        if (column.shown && column.reserves && !column.active) {
            openColumn(false, true);
        } else {
            toggleColumn(true);
        }
    }

    toolTipMainText: root.t("Notifications", "Notifiche")
    toolTipSubText: {
        var lines = [];

        if (jobAggregator.count > 0) {
            let description = i18ndp(root.domain, "%1 running job", "%1 running jobs", jobAggregator.count);

            if (jobAggregator.summary) {
                if (jobAggregator.percentage > 0) {
                    description = i18ndc(root.domain, "Job title (percentage)", "%1 (%2%)", jobAggregator.summary, jobAggregator.percentage);
                } else {
                    description = jobAggregator.summary;
                }
            } else if (jobAggregator.percentage > 0) {
                description = i18ndp(root.domain, "%1 running job (%2%)", "%1 running jobs (%2%)", jobAggregator.count, jobAggregator.percentage);
            }

            lines.push(description);
        }

        if (!NotificationManager.Server.valid) {
            lines.push(i18nd(root.domain, "Notification service not available"));
        } else {
            // Any notification that is newer than "lastRead" is "unread"
            // since it doesn't know the popup is on screen which makes the user see it
            var actualUnread = root.unreadCount;
            if (actualUnread > 0) {
                lines.push(i18ndp(root.domain, "%1 unread notification", "%1 unread notifications", actualUnread));
            }

            const dismissedResidents = historyModel.dismissedResidentNotificationsCount;
            if (dismissedResidents > 0) {
                lines.push(i18ndp(root.domain, "%1 active notification", "%1 active notifications", dismissedResidents));
            }

            if (Notifications.Globals.inhibited) {
                var inhibitedUntil = notificationSettings.notificationsInhibitedUntil
                var inhibitedUntilTime = inhibitedUntil.getTime();
                var inhibitedUntilValid = !isNaN(inhibitedUntilTime);
                var dateNow = Date.now();

                // Show until time if valid but not if too far in the future
                // TODO check app inhibition, too
                if (inhibitedUntilValid && inhibitedUntilTime - dateNow > 0
                        && inhibitedUntilTime - dateNow < 100 * 24 * 60 * 60 * 1000 /* 100 days*/) {
                        lines.push(i18nd(root.domain, "Do not disturb until %1; middle-click to exit now",
                                     KCoreAddons.Format.formatRelativeDateTime(inhibitedUntil, Locale.ShortFormat)));
                } else {
                    lines.push(i18nd(root.domain, "Do not disturb mode active; middle-click to exit"));
                }
            } else {
                if (lines.length === 0) {
                    lines.push(i18nd(root.domain, "No unread notifications"));
                }
                lines.push(i18nd(root.domain, "Middle-click to enter do not disturb mode"));
            }
        }

        return lines.join("\n");
    }

    // --- the column

    readonly property alias columnShown: column.shown
    readonly property bool columnCovered: cover.item?.covered ?? false
    // the popups go beside it
    readonly property int columnBreadth: columnInView ? column.breadth : 0
    readonly property bool columnOnLeft: column.onLeft
    readonly property bool columnInView: columnShown && !columnCovered
    onColumnInViewChanged: if (!columnInView) {
        ngRows.see();
    }
    // (for global/Globals.qml)
    function holds(id: string, job: bool): bool {
        return ngRows.holds(id, job);
    }
    function see() {
        ngRows.see();
    }
    onColumnShownChanged: {
        Notifications.Globals.rateColumns();
        if (!columnShown) {
            historyModel.lastRead = undefined; // reset to now
        }
    }
    onColumnCoveredChanged: {
        Notifications.Globals.rateColumns();
        // (what comes now he does not see: from here on it is new)
        if (columnShown && columnCovered) {
            historyModel.lastRead = undefined;
        }
    }

    // (a click on the popup that says something is back)
    readonly property Connections returns: Connections {
        target: Notifications.NgHistory
        function onReturned(id) {
            if (Notifications.Globals.plasmoidItem === root) {
                root.openColumn(false, false);
            }
        }
    }

    // @p keyed: with the keyboard, which then shows where it is
    function openColumn(quietly: bool, keyed: bool) {
        if (column.shown) {
            column.open();
            if (keyed) {
                content.item?.enter(true);
            }
            return;
        }
        Notifications.Globals.popupNotificationsModel.hideInhibitionSummary();
        content.asynchronous = false;
        content.active = true;
        column.open(quietly);
        content.item?.enter(keyed);
        remember(true);
    }
    function closeColumn() {
        column.dismiss();
        remember(false);
    }
    function toggleColumn(keyed: bool) {
        if (column.shown) {
            closeColumn();
        } else {
            openColumn(false, keyed);
        }
    }
    // Beside the windows it is there again at the next login. (Not told from the window itself: it goes at the logout too)
    function remember(open: bool) {
        Plasmoid.configuration.open = open && Plasmoid.configuration.reserve;
    }
    function setMode(reserves: bool) {
        Plasmoid.configuration.reserve = reserves;
        remember(column.shown);
    }

    // (as a property: as a child it would be a window that belongs to the panel's)
    readonly property Notifications.ColumnWindow window: Notifications.ColumnWindow {
        id: column
        title: root.t("Notifications", "Notifiche")
        location: Plasmoid.location
        reserves: Plasmoid.configuration.reserve
        // (as wide as he pulled it, never so narrow that its head does not fit)
        property int wanted: 0
        readonly property int asked: wanted > 0 ? wanted : Plasmoid.configuration.breadth
        breadth: Math.min(asked > 0 ? Math.max(Notifications.NgLook.px(360), Math.min(asked, Notifications.NgLook.px(900))) : Notifications.NgLook.px(400), Math.round(root.Screen.width * (asked > 0 ? 0.6 : 0.8)))
        // (at the login it is not open yet, and has to be)
        onReservesChanged: if (shown || !reserves) {
            root.remember(shown);
        }
        onLeft: if (!reserves) {
            root.closeColumn();
        }
        onCloseRequested: root.closeColumn()
        onPanelThereChanged: if (!panelThere) {
            lost.restart();
        }

        // Made in a quiet moment after the login, so that the first opening is as quick as the others
        mainItem: Loader {
            id: content
            active: false
            asynchronous: true
            focus: true
            sourceComponent: Notifications.NgSheet {
                frame: column
                rows: ngRows
                settings: notificationSettings
                onCloseRequested: root.closeColumn()
                onBreadthAsked: breadth => column.wanted = Math.round(breadth)
                onBreadthChosen: {
                    if (column.wanted > 0) {
                        Plasmoid.configuration.breadth = column.breadth;
                    }
                    column.wanted = 0;
                }
                onBreadthReset: Plasmoid.configuration.breadth = 0
                onModeChosen: reserves => root.setMode(reserves)
                onSettingsRequested: {
                    if (!column.reserves) {
                        root.closeColumn();
                    }
                    Plasmoid.internalAction("configure").trigger();
                }
            }
        }
    }
    Timer {
        running: true
        interval: 4000
        onTriggered: content.active = true
    }
    // The screen was unplugged, and the panel went with it: without its bell nobody could close the column on another screen
    Timer {
        id: lost
        interval: 300
        onTriggered: if (!column.panelThere) {
            column.dismiss();
        }
    }
    // At the login, and when the screen is there again. (When the panel is there: the column goes beside it, not the other way round)
    Timer {
        running: Plasmoid.configuration.open && Plasmoid.configuration.reserve && !column.shown && column.panelThere && !Plasmoid.gone
        interval: 500
        onTriggered: root.openColumn(true, false)
    }
    Connections {
        target: Plasmoid
        // A new panel would come after the column, and would be narrowed by it
        function onPanelAdded() {
            if (column.shown && column.reserves) {
                afresh.restart();
            }
        }
        function onGoneChanged() {
            if (Plasmoid.gone) {
                column.dismiss();
                Notifications.Globals.forget(root);
            } else {
                Notifications.Globals.adopt(root);
            }
        }
    }
    Timer {
        id: afresh
        interval: 800
        onTriggered: column.remap()
    }

    // A window at full screen lies over the column as long as it is the active one, or the active one is on another screen
    // (Window::isActiveFullScreen in KWin)
    Loader {
        id: cover
        active: column.shown
        sourceComponent: TaskManager.TasksModel {
            id: tasks
            property bool covered: false
            groupMode: TaskManager.TasksModel.GroupDisabled
            readonly property TaskManager.VirtualDesktopInfo desktops: TaskManager.VirtualDesktopInfo { }
            readonly property TaskManager.ActivityInfo activities: TaskManager.ActivityInfo { }
            filterByVirtualDesktop: true
            virtualDesktop: desktops.currentDesktop
            filterByActivity: true
            activity: activities.currentActivity
            function here(one): bool {
                const there = tasks.data(one, TaskManager.AbstractTasksModel.ScreenGeometry);
                return !there || (there.x === root.Screen.virtualX && there.y === root.Screen.virtualY);
            }
            function look() {
                let full = false;
                for (let i = 0; i < tasks.count && !full && !column.active; ++i) {
                    const one = tasks.index(i, 0);
                    full = !!tasks.data(one, TaskManager.AbstractTasksModel.IsFullScreen) && !tasks.data(one, TaskManager.AbstractTasksModel.IsMinimized) && here(one);
                }
                const active = tasks.activeTask;
                if (!full) {
                    covered = false;
                } else if (active.valid) {
                    covered = !here(active) || !!tasks.data(active, TaskManager.AbstractTasksModel.IsFullScreen);
                }
                // (else a panel or the desktop is the active one: it stays as it was)
            }
            onActiveTaskChanged: look()
            onDataChanged: look()
            onCountChanged: look()
            readonly property bool away: !column.active
            onAwayChanged: look()
            Component.onCompleted: look()
        }
    }

    // NG: every notification and job of now, and what of them is told to the history
    Notifications.NgRows {
        id: ngRows
        settings: notificationSettings
        lastRead: historyModel.lastRead
    }

    NotificationManager.Settings {
        id: notificationSettings
    }

    NotificationManager.Notifications {
        id: historyModel
        showExpired: true
        showDismissed: true
        showJobs: notificationSettings.jobsInNotifications
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupApplicationsFlat
        groupLimit: 2
        expandUnread: true
        ignoreBlacklistDuringInhibition: true
        blacklistedDesktopEntries: notificationSettings.historyBlacklistedApplications
        blacklistedNotifyRcNames: notificationSettings.historyBlacklistedServices
        urgencies: {
            var urgencies = NotificationManager.Notifications.CriticalUrgency
                          | NotificationManager.Notifications.NormalUrgency;
            if (notificationSettings.lowPriorityHistory) {
                urgencies |= NotificationManager.Notifications.LowUrgency;
            }
            return urgencies;
        }

        // NG: (the list does not close when Plasma has nothing: the history is still in it)
    }

    Notifications.JobAggregator {
        id: jobAggregator
        sourceModel: NotificationManager.Notifications {
            id: jobAggregatorModel
            showExpired: historyModel.showExpired
            showDismissed: historyModel.showDismissed
            showJobs: historyModel.showJobs
            showNotifications: false
            blacklistedDesktopEntries: historyModel.blacklistedDesktopEntries
            blacklistedNotifyRcNames: historyModel.blacklistedNotifyRcNames
            urgencies: historyModel.urgencies
        }
    }

    function clearNotificationHistoryAndShowOsd() {
        // NG: (the same as the button of the list, also when only the history on the disk has something)
        if (ngRows.clear()) {
            Notifications.Globals.shortcuts?.showNotificationsHistoryCleaned();
        }
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            // NG: (what still waits for him stays)
            text: root.t("Clear what is over", "Togli quello che è finito")
            icon.name: "edit-clear-history"
            visible: historyModel.expiredNotificationsCount > 0 || root.ngEntries.some(entry => ["past", "solved", "untilRestart"].includes(entry.state))
            onTriggered: ngRows.clear()
        },
        PlasmaCore.Action {
            text: root.t("What is kept…", "Che cosa resta…")
            icon.name: "view-history"
            onTriggered: {
                root.openColumn(false, false);
                content.item?.keep();
            }
        },
        PlasmaCore.Action {
            text: root.t("Do not disturb", "Non disturbare")
            icon.name: "notifications-disabled"
            checkable: true
            checked: Notifications.Globals.inhibited
            onTriggered: {
                Notifications.Globals.toggleDoNotDisturbMode();
                checked = Qt.binding(() => Notifications.Globals.inhibited);
            }
        },
        PlasmaCore.Action {
            text: root.t("Notification settings of the system…", "Impostazioni delle notifiche del sistema…")
            icon.name: "preferences-desktop-notification-bell"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_notifications")
            onTriggered: Notifications.NgHistory.openPage("kcm_ngnotifications", "kcm_notifications")
        }
    ]

    Component.onCompleted: Notifications.Globals.adopt(root)
    Component.onDestruction: Notifications.Globals.forget(root)

    // The user requested to show the notifications popup, probably by
    // clicking the "Missed Notifications in Do Not Disturb" notification.
    component Asked: Connections {
        function onShowNotificationsRequested(): void {
            if (root === Notifications.Globals.plasmoidItem) {
                root.openColumn(false, false);
            }
        }
    }
    Asked {
        target: Notifications.Globals.popupNotificationsModel
    }
    Asked {
        target: Notifications.Globals.stock?.popupNotificationsModel ?? null
    }
}
