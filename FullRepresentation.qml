/*
    SPDX-FileCopyrightText: 2018-2019 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// NG: the list of the notifications is the column of ng/NgColumn.qml. Plasma's own list, with its groups by program, was here.

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

import org.kde.notificationmanager as NotificationManager
import plasma.applet.org.kde.plasma.notifications as Notifications

PlasmaExtras.Representation {
    id: fullRepresentationRoot

    required property PlasmoidItem appletInterface
    required property NotificationManager.Settings notificationSettings
    required property NotificationManager.Notifications historyModel
    required property Notifications.NgRows rows

    readonly property int clearable: column.clearable
    // the tray makes its window as high as this (systemtray/ExpandedRepresentation.qml)
    readonly property real ngWantedHeight: column.wantedHeight
    // and wider with larger letters
    readonly property real ngWantedWidth: Kirigami.Units.gridUnit * 24 * Notifications.NgLook.zoom

    // the ground under the whole window, still see-through
    readonly property color ngVeil: Notifications.NgLook.veil

    function keep() {
        column.keeping = !column.keeping;
    }

    Layout.minimumWidth: Kirigami.Units.gridUnit * 12
    Layout.minimumHeight: Kirigami.Units.gridUnit * 12
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredHeight: Math.min(Kirigami.Units.gridUnit * 40, Math.max(Kirigami.Units.gridUnit * 16, ngWantedHeight))
    Layout.maximumWidth: Kirigami.Units.gridUnit * 80
    Layout.maximumHeight: Kirigami.Units.gridUnit * 40

    Layout.fillHeight: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    collapseMarginsHint: true

    Notifications.NgColumn {
        id: column
        anchors.fill: parent
        focus: true
        rows: fullRepresentationRoot.rows
        settings: fullRepresentationRoot.notificationSettings
        shown: fullRepresentationRoot.appletInterface.expanded
    }
}
