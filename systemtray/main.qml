/*
    SPDX-FileCopyrightText: 2011 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2020 Konrad Materka <materka@gmail.com>
    SPDX-FileCopyrightText: 2026 Nathaniel Krebs <areyoufeelingitnowmrkrebs@gmail.com>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.draganddrop as DnD
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.ksvg as KSvg
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.workspace.dbus as DBus
import org.kde.notificationmanager as NotificationManager
import QtQuick.Shapes

ContainmentItem {
    id: root

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool reverseLayout: Plasmoid.configuration.reverseIconOrder

    Layout.minimumWidth: vertical ? Kirigami.Units.iconSizes.small : mainLayout.implicitWidth + Kirigami.Units.smallSpacing
    Layout.minimumHeight: vertical ? mainLayout.implicitHeight + Kirigami.Units.smallSpacing : Kirigami.Units.iconSizes.small

    LayoutMirroring.enabled: !vertical && ((Application.layoutDirection === Qt.RightToLeft) !== reverseLayout)
    LayoutMirroring.childrenInherit: true

    readonly property alias systemTrayState: systemTrayState
    readonly property alias itemSize: tasksGrid.itemSize
    readonly property alias visibleLayout: tasksGrid
    readonly property alias hiddenLayout: expandedRepresentation.hiddenLayout
    readonly property bool oneRowOrColumn: tasksGrid.rowsOrColumns === 1

    readonly property alias hiddenModel: hiddenModel

    Component.onCompleted: {
        // We need all the plasmoiditems to be there for correct working of shortcuts.
        // Instantiators create the plasmoiditems: ensure this is done after
        // this containmentitem actually  exists so they can be immediately parented properly
        // set active and not the model, as this will cause an assert deep in Qt
        activeInstantiator.active = true;
        hiddenInstantiator.active = true;
    }

    Connections {
        target: Plasmoid
        function onActivated() {
            systemTrayState.expanded = !systemTrayState.expanded;
        }
    }

    KItemModels.KSortFilterProxyModel {
        id: activeModel
        filterRoleName: "effectiveStatus"
        dynamicSortFilter: !systemTrayState.expanded
        filterRowCallback: (sourceRow, sourceParent) => {
            let value = sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole);
            return value === PlasmaCore.Types.ActiveStatus;
        }
        Component.onCompleted: sourceModel = Plasmoid.systemTrayModel // avoid unnecessary binding, it causes loops
    }

    KItemModels.KSortFilterProxyModel {
        id: hiddenModel
        filterRoleName: "effectiveStatus"
        dynamicSortFilter: !systemTrayState.expanded
        filterRowCallback: (sourceRow, sourceParent) => {
            let value = sourceModel.data(sourceModel.index(sourceRow, 0, sourceParent), filterRole);
            return value === PlasmaCore.Types.PassiveStatus
        }
        Component.onCompleted: sourceModel = Plasmoid.systemTrayModel // avoid unnecessary binding, it causes loops
    }

    // Re-evaluate filters when the popup closes to apply any status changes
    // that accumulated while the popup was open
    Connections {
        target: systemTrayState
        function onExpandedChanged() {
            if (!systemTrayState.expanded) {
                activeModel.invalidateFilter();
                hiddenModel.invalidateFilter();
            }
        }
    }

    Instantiator {
        id: hiddenInstantiator
        // It's important that those are inactive at creation time
        // to not create plasmoiditems too soon
        active: false
        model: hiddenModel
        delegate: Connections {
            required property QtObject applet
            required property int row
            target: applet
            function onExpandedChanged(expanded: bool) {
                if (expanded) {
                    systemTrayState.setActiveApplet(applet, row)
                }
            }
        }
    }

    Instantiator {
        id: activeInstantiator
        active: false
        model:activeModel
        delegate: Connections {
            required property QtObject applet
            required property int row
            target: applet
            function onExpandedChanged(expanded: bool) {
                if (expanded) {
                    systemTrayState.setActiveApplet(applet, row)
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent

        onWheel: wheel => {
            // Don't propagate unhandled wheel events
            wheel.accepted = true;
        }

        SystemTrayState {
            id: systemTrayState
        }

        CurrentItemHighLight {
            location: Plasmoid.location
            parent: root
        }

        DnD.DropArea {
            anchors.fill: parent

            preventStealing: true

            /** Extracts the name of the system tray applet in the drag data if present
            * otherwise returns null*/
            function systemTrayAppletName(event) {
                if (event.mimeData.formats.indexOf("text/x-plasmoidservicename") < 0) {
                    return null;
                }
                const plasmoidId = event.mimeData.getDataAsByteArray("text/x-plasmoidservicename");

                if (!Plasmoid.isSystemTrayApplet(plasmoidId)) {
                    return null;
                }
                return plasmoidId;
            }

            onDragEnter: event => {
                if (!systemTrayAppletName(event)) {
                    event.ignore();
                }
            }

            onDrop: event => {
                const plasmoidId = systemTrayAppletName(event);
                if (!plasmoidId) {
                    event.ignore();
                    return;
                }

                if (Plasmoid.configuration.extraItems.indexOf(plasmoidId) < 0) {
                    const extraItems = Plasmoid.configuration.extraItems;
                    extraItems.push(plasmoidId);
                    Plasmoid.configuration.extraItems = extraItems;
                }
            }
        }


        //Main Layout
        GridLayout {
            id: mainLayout

            rowSpacing: 0
            columnSpacing: 0
            anchors.fill: parent

            flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight

            // NG: a job minimised out of its popup, as a pill beside the tray: how far it has come and how long it has
            // still to go. Under the pointer what it is, clicked its popup comes back. The jobs of files are left to
            // Dolphin NG's title bar while one of its windows shows them (it holds org.kde.ng.JobsShown).
            Item {
                id: ngJobPill

                Layout.row: 0
                Layout.column: 0
                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: Kirigami.Units.smallSpacing
                implicitWidth: ngPillRow.implicitWidth + Kirigami.Units.smallSpacing * 3
                implicitHeight: Math.min(root.height, Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2)
                visible: !root.vertical && job !== null

                readonly property color accent: Kirigami.Theme.hoverColor
                property QtObject job: null
                property int others: 0

                function pick() {
                    let found = null;
                    let count = 0;
                    for (let i = 0; i < ngRows.count; ++i) {
                        const row = ngRows.objectAt(i);
                        if (!row || !row.dismissed || row.jobState === NotificationManager.Notifications.JobStateStopped) {
                            continue;
                        }
                        const ofFiles = row.jobDetails && ((row.jobDetails.destUrl?.toString() ?? "") !== "" || (row.jobDetails.descriptionValue1 ?? "").indexOf(":/") > 0);
                        if (ofFiles && ngShown.registered) {
                            continue;
                        }
                        found = row;
                        ++count;
                    }
                    job = found;
                    others = Math.max(0, count - 1);
                }

                function remaining(row) {
                    const d = row?.jobDetails;
                    if (!d || !d.speed || !d.totalBytes) {
                        return "";
                    }
                    const s = Math.max(0, (Number(d.totalBytes) - Number(d.processedBytes)) / Number(d.speed));
                    if (s < 60) {
                        return i18ndc("plasma_applet_org.kde.plasma.systemtray", "seconds left, short", "%1 s", Math.ceil(s));
                    }
                    if (s < 3600) {
                        return i18ndc("plasma_applet_org.kde.plasma.systemtray", "minutes left, short", "%1 min", Math.ceil(s / 60));
                    }
                    return i18ndc("plasma_applet_org.kde.plasma.systemtray", "hours left, short", "%1 h", (s / 3600).toFixed(1));
                }

                DBus.DBusServiceWatcher {
                    id: ngShown
                    busType: DBus.BusType.Session
                    watchedService: "org.kde.ng.JobsShown"
                    onRegisteredChanged: ngJobPill.pick()
                }

                NotificationManager.Notifications {
                    id: ngJobs
                    showNotifications: false
                    showJobs: true
                    showExpired: true
                    showDismissed: true
                    showAddedDuringInhibition: true
                    groupMode: NotificationManager.Notifications.GroupDisabled
                    sortMode: NotificationManager.Notifications.SortByDate
                    sortOrder: Qt.AscendingOrder
                }

                Instantiator {
                    id: ngRows
                    model: ngJobs
                    delegate: QtObject {
                        required property var model
                        required property bool dismissed
                        required property int jobState
                        required property int percentage
                        required property string summary
                        required property QtObject jobDetails
                        onDismissedChanged: ngJobPill.pick()
                        onJobStateChanged: ngJobPill.pick()
                    }
                    onObjectAdded: ngJobPill.pick()
                    onObjectRemoved: ngJobPill.pick()
                }

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Qt.alpha(ngJobPill.accent, ngPillMouse.containsMouse ? 0.26 : 0.16)
                    border.width: 1
                    border.color: Qt.alpha(ngJobPill.accent, 0.45)
                }

                Row {
                    id: ngPillRow
                    anchors.verticalCenter: parent.verticalCenter
                    x: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    // the ring: the whole of the job faint, how far it has come in the accent
                    Shape {
                        id: ngRing
                        anchors.verticalCenter: parent.verticalCenter
                        width: ngJobPill.implicitHeight - Kirigami.Units.smallSpacing * 2
                        height: width
                        preferredRendererType: Shape.CurveRenderer
                        readonly property real r: width / 2 - 2
                        ShapePath {
                            strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.2)
                            strokeWidth: 3
                            fillColor: "transparent"
                            PathAngleArc { centerX: ngRing.width / 2; centerY: ngRing.height / 2; radiusX: ngRing.r; radiusY: ngRing.r; startAngle: 0; sweepAngle: 360 }
                        }
                        ShapePath {
                            strokeColor: ngJobPill.accent
                            strokeWidth: 3
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            PathAngleArc { centerX: ngRing.width / 2; centerY: ngRing.height / 2; radiusX: ngRing.r; radiusY: ngRing.r; startAngle: -90; sweepAngle: 3.6 * (ngJobPill.job?.percentage ?? 0) }
                        }
                    }
                    PlasmaComponents3.Label {
                        anchors.verticalCenter: parent.verticalCenter
                        // (the first word of the job's name: "Copying", "Copia in corso" -> "Copia")
                        text: (ngJobPill.job?.summary ?? "").split(" ")[0] + (ngJobPill.others > 0 ? " +" + ngJobPill.others : "")
                        font.weight: Font.DemiBold
                        textFormat: Text.PlainText
                    }
                    PlasmaComponents3.Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: (ngJobPill.job?.percentage ?? 0) + "%"
                        color: ngJobPill.accent
                        font.weight: Font.Bold
                        textFormat: Text.PlainText
                    }
                    PlasmaComponents3.Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ngJobPill.remaining(ngJobPill.job)
                        visible: text !== ""
                        opacity: 0.7
                        textFormat: Text.PlainText
                    }
                }

                // (the time left changes as the job goes, not with a property of the row: read it again every second)
                Timer {
                    interval: 1000
                    repeat: true
                    running: ngJobPill.visible
                    onTriggered: ngJobPill.jobChanged()
                }

                PlasmaCore.ToolTipArea {
                    id: ngPillTip
                    anchors.fill: parent
                    mainText: ngJobPill.job?.summary ?? ""
                    subText: {
                        const d = ngJobPill.job?.jobDetails;
                        if (!d) {
                            return "";
                        }
                        const parts = [];
                        if (d.descriptionValue1) {
                            parts.push(d.descriptionValue1.replace(/\/+$/, "").split("/").pop());
                        }
                        if (Number(d.totalFiles) > 1) {
                            parts.push(i18ndc("plasma_applet_org.kde.plasma.systemtray", "files done of all", "%1 of %2 files", Number(d.processedFiles), Number(d.totalFiles)));
                        }
                        if (Number(d.speed) > 0) {
                            parts.push(i18ndc("plasma_applet_org.kde.plasma.systemtray", "speed", "%1/s", Qt.locale().formattedDataSize(Number(d.speed))));
                        }
                        parts.push(i18ndc("plasma_applet_org.kde.plasma.systemtray", "on a click", "Click to show it again"));
                        return parts.join("<br>");
                    }
                    MouseArea {
                        id: ngPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (ngJobPill.job) {
                                ngJobPill.job.model.dismissed = false;
                            }
                        }
                    }
                }
            }

            GridView {
                id: tasksGrid

                Layout.row: root.vertical && root.reverseLayout ? 1 : 0 // Explicitly define grid coordinates
                Layout.column: root.vertical ? 0 : 1                    // to prevent overlapping (NG: after the job pill)

                Layout.alignment: Qt.AlignCenter

                interactive: false //disable features we don't need
                flow: root.vertical ? GridView.LeftToRight : GridView.TopToBottom

                // Tell the grid to populate bottom-to-top when flipped on a vertical panel
                verticalLayoutDirection: (root.vertical && root.reverseLayout) ? GridView.BottomToTop : GridView.TopToBottom

                // The icon size to display when not using the auto-scaling setting
                readonly property int smallIconSize: Kirigami.Units.iconSizes.smallMedium

                readonly property bool autoSize: Plasmoid.configuration.scaleIconsToFit

                readonly property int gridThickness: root.vertical ? root.width : root.height
                // Should change to 2 rows/columns on a 56px panel (in standard DPI)
                readonly property int rowsOrColumns: autoSize ? 1 : Math.max(1, Math.min(count, Math.floor(gridThickness / (smallIconSize + Kirigami.Units.smallSpacing))))

                // Add margins only if the panel is larger than a small icon (to avoid large gaps between tiny icons)
                readonly property int cellSpacing: Kirigami.Units.smallSpacing * Plasmoid.configuration.iconSpacing
                readonly property int smallSizeCellLength: gridThickness < smallIconSize ? smallIconSize : smallIconSize + cellSpacing

                cellHeight: {
                    if (root.vertical) {
                        return autoSize ? itemSize + (gridThickness < itemSize ? 0 : cellSpacing) : smallSizeCellLength
                    } else {
                        return autoSize ? root.height : Math.floor(root.height / rowsOrColumns)
                    }
                }
                cellWidth: {
                    if (root.vertical) {
                        return autoSize ? root.width : Math.floor(root.width / rowsOrColumns)
                    } else {
                        return autoSize ? itemSize + (gridThickness < itemSize ? 0 : cellSpacing) : smallSizeCellLength
                    }
                }

                //depending on the form factor, we are calculating only one dimension, second is always the same as root/parent
                implicitHeight: root.vertical ? cellHeight * Math.ceil(count / rowsOrColumns) : root.height
                implicitWidth: !root.vertical ? cellWidth * Math.ceil(count / rowsOrColumns) : root.width

                readonly property int itemSize: {
                    if (autoSize) {
                        return Kirigami.Units.iconSizes.roundedIconSize(Math.min(Math.min(root.width, root.height) / rowsOrColumns, Kirigami.Units.iconSizes.enormous))
                    } else {
                        return smallIconSize
                    }
                }

                model: activeModel

                delegate: ItemLoader {
                    id: delegate

                    width: tasksGrid.cellWidth
                    height: tasksGrid.cellHeight

                    // We need to recalculate the stacking order of the z values due to how keyboard navigation works
                    // the tab order depends exclusively from this, so we redo it as the position in the list
                    // ensuring tab navigation focuses the expected items
                    Component.onCompleted: {
                        let item = tasksGrid.itemAtIndex(index - 1);
                        if (item) {
                            Plasmoid.stackItemBefore(delegate, item)
                        } else {
                            item = tasksGrid.itemAtIndex(index + 1);
                        }
                        if (item) {
                            Plasmoid.stackItemAfter(delegate, item)
                        }
                    }
                }
            }

            ExpanderArrow {
                id: expander

                Layout.row: root.vertical && !root.reverseLayout ? 1 : 0 // Explicitly define grid coordinates
                Layout.column: root.vertical ? 0 : 2                     // to prevent overlapping (NG: after the job pill)

                Layout.fillWidth: vertical
                Layout.fillHeight: !vertical
                Layout.alignment: vertical ? Qt.AlignVCenter : Qt.AlignHCenter
                iconSize: tasksGrid.itemSize
                visible: root.hiddenLayout.itemCount > 0
            }
        }

        Timer {
            id: expandedSync
            interval: 100
            onTriggered: systemTrayState.expanded = dialog.visible;
        }

        //Main popup
        PlasmaCore.AppletPopup {
            id: dialog
            objectName: "popupWindow"
            visualParent: root
            popupDirection: switch (Plasmoid.location) {
                case PlasmaCore.Types.TopEdge:
                    return Qt.BottomEdge
                case PlasmaCore.Types.LeftEdge:
                    return Qt.RightEdge
                case PlasmaCore.Types.RightEdge:
                    return Qt.LeftEdge
                default:
                    return Qt.TopEdge
            }
            margin: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersFloatingApplets) ? Kirigami.Units.largeSpacing : 0

            Behavior on margin {
                NumberAnimation {
                    // Since the panel animation won't be perfectly in sync,
                    // using a duration larger than the panel animation results
                    // in a better-looking animation.
                    duration: Kirigami.Units.veryLongDuration
                    easing.type: Easing.OutCubic
                }
            }

            floating: Plasmoid.location == PlasmaCore.Desktop

            removeBorderStrategy: Plasmoid.location === PlasmaCore.Types.Floating
                ? PlasmaCore.AppletPopup.AtScreenEdges
                : PlasmaCore.AppletPopup.AtScreenEdges | PlasmaCore.AppletPopup.AtPanelEdges


            hideOnWindowDeactivate: !Plasmoid.configuration.pin
            visible: systemTrayState.expanded
            appletInterface: root

            backgroundHints: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersOpaqueBackground) ? PlasmaCore.AppletPopup.SolidBackground : PlasmaCore.AppletPopup.StandardBackground

            // NG: the size it has for every other applet (see ngColumn in ExpandedRepresentation.qml), and the one the column was given
            property size ngUsual: Qt.size(0, 0)
            property size ngGiven: Qt.size(0, 0)
            readonly property bool ngColumn: expandedRepresentation.ngColumn
            readonly property size ngWanted: Qt.size(expandedRepresentation.Layout.minimumWidth, expandedRepresentation.Layout.minimumHeight)
            // (a size that is not the one given is his, made by hand)
            function ngBack() {
                if (ngUsual.height > 0) {
                    if (Math.abs(height - ngGiven.height) < 2) {
                        height = ngUsual.height;
                    }
                    if (Math.abs(width - ngGiven.width) < 2) {
                        width = ngUsual.width;
                    }
                    ngUsual = Qt.size(0, 0);
                }
            }
            // the window grows by itself with its smallest size, it does not get smaller again
            function ngFit() {
                if (!ngColumn || ngUsual.height <= 0) {
                    return;
                }
                const next = Qt.size(Math.max(ngUsual.width, ngWanted.width + leftPadding + rightPadding), Math.max(Math.min(ngUsual.height, expandedRepresentation.ngRoom.height + topPadding + bottomPadding), ngWanted.height + topPadding + bottomPadding));
                if (ngGiven.height <= 0 || Math.abs(height - ngGiven.height) < 2) {
                    height = next.height;
                }
                if (ngGiven.width <= 0 || Math.abs(width - ngGiven.width) < 2) {
                    width = next.width;
                }
                ngGiven = next;
            }
            onNgWantedChanged: Qt.callLater(ngFit)
            onNgColumnChanged: {
                if (ngColumn) {
                    ngUsual = Qt.size(width, height);
                    ngGiven = Qt.size(0, 0);
                    Qt.callLater(ngFit);
                } else {
                    Qt.callLater(ngBack);
                }
            }

            onVisibleChanged: {
                if (!visible) {
                    // (now, before the window writes its size down)
                    ngBack();
                    expandedSync.restart();
                } else {
                    dialog.requestActivate();
                    if (expandedRepresentation.plasmoidContainer.visible) {
                        expandedRepresentation.plasmoidContainer.forceActiveFocus();
                    } else if (expandedRepresentation.hiddenLayout.visible) {
                        expandedRepresentation.hiddenLayout.forceActiveFocus();
                    }
                }
            }
            mainItem: ExpandedRepresentation {
                id: expandedRepresentation

                ngRoom: {
                    const free = root.availableScreenRect, gap = 2 * dialog.margin;
                    return Qt.size(free.width - dialog.leftPadding - dialog.rightPadding - gap, Math.min(free.height - gap, Math.floor(Screen.height * 0.95)) - dialog.topPadding - dialog.bottomPadding);
                }

                Keys.onEscapePressed: event => {
                    systemTrayState.expanded = false
                }

                // Being there forces the items to fully load, and they will be reparented in the stack one by one, this item is *never* visible
                // it's important this item is parented to the popup, otherwise the full representation will be reparented every time the popup opens or closes
                Item {
                    id: preloadedStorage
                    visible: false
                }

                // Draws a line between the applet dialog and the panel
                KSvg.SvgItem {
                    id: separator
                    // Only draw for popups of panel applets, not desktop applets
                    visible: [PlasmaCore.Types.TopEdge, PlasmaCore.Types.LeftEdge, PlasmaCore.Types.RightEdge, PlasmaCore.Types.BottomEdge]
                        .includes(Plasmoid.location) && !dialog.margin
                    anchors {
                        topMargin: -dialog.topPadding
                        leftMargin: -dialog.leftPadding
                        rightMargin: -dialog.rightPadding
                        bottomMargin: -dialog.bottomPadding
                    }
                    z: 999 /* Draw the line on top of the applet */
                    elementId: (Plasmoid.location === PlasmaCore.Types.TopEdge || Plasmoid.location === PlasmaCore.Types.BottomEdge) ? "horizontal-line" : "vertical-line"
                    imagePath: "widgets/line"
                    // QTBUG-120464: Use AnchorChanges instead of bindings as it's officially supported: https://doc.qt.io/qt-6/qtquick-positioning-anchors.html#changing-anchors
                    states: [
                        State {
                            when: Plasmoid.location === PlasmaCore.Types.TopEdge
                            AnchorChanges {
                                target: separator
                                anchors {
                                    top: separator.parent.top
                                    left: separator.parent.left
                                    right: separator.parent.right
                                }
                            }
                            PropertyChanges {
                                separator.height: 1
                            }
                        },
                        State {
                            when: Plasmoid.location === PlasmaCore.Types.LeftEdge
                            AnchorChanges {
                                target: separator
                                anchors {
                                    left: separator.parent.left
                                    top: separator.parent.top
                                    bottom: separator.parent.bottom
                                }
                            }
                            PropertyChanges {
                                separator.width: 1
                            }
                        },
                        State {
                            when: Plasmoid.location === PlasmaCore.Types.RightEdge
                            AnchorChanges {
                                target: separator
                                anchors {
                                    top: separator.parent.top
                                    right: separator.parent.right
                                    bottom: separator.parent.bottom
                                }
                            }
                            PropertyChanges {
                                separator.width: 1
                            }
                        },
                        State {
                            when: Plasmoid.location === PlasmaCore.Types.BottomEdge
                            AnchorChanges {
                                target: separator
                                anchors {
                                    left: separator.parent.left
                                    right: separator.parent.right
                                    bottom: separator.parent.bottom
                                }
                            }
                            PropertyChanges {
                                separator.height: 1
                            }
                        }
                    ]
                }

                LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
                LayoutMirroring.childrenInherit: true
            }
        }
    }
}
