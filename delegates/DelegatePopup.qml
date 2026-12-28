/*
    SPDX-FileCopyrightText: 2018-2019 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2024 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons

import org.kde.notificationmanager as NotificationManager
import plasma.applet.org.morzilla.ngnotify as Notifications

import "../components" as Components


BaseDelegate {
    id: delegateRoot

    Layout.preferredWidth: (footerLoader.item as Item)?.implicitWidth ?? -1

    body: bodyLabel
    icon: icon
    footer: footerLoader.item as Item
    columns: 3

    Accessible.role: Accessible.Notification

    // NG: the content a little further in from the popup's edge than the frame puts it, the same for all of it
    readonly property int ngInset: Kirigami.Units.smallSpacing // (with Breeze NG's popup frame of 8 px: 12 from the edge in all)
    // NG: a job going on, in a popup: its name large, and how far it has come beside it, large and in the accent (L1)
    readonly property bool ngBigJob: !modelInterface.inHistory
        && modelInterface.notificationType === NotificationManager.Notifications.JobType
        && modelInterface.jobState !== NotificationManager.Notifications.JobStateStopped

    readonly property int __firstColumn: modelInterface.urgency === NotificationManager.Notifications.CriticalUrgency ? 1 : 0

    PlasmaExtras.PlasmoidHeading {
        id: heading
        topInset: 0
        Layout.fillWidth: true
        Layout.columnSpan: delegateRoot.__firstColumn + 2
        bottomPadding: 0
        // We want the close button borders to touch popup borders
        leftPadding: delegateRoot.ngInset // (NG: in from the edge like the rest, its buttons too)
        rightPadding: delegateRoot.ngInset

        // HACK PlasmoidHeading is a QQC2 Control which accepts left mouse button by default,
        // which breaks the popup default action mouse handler, cf. QTBUG-89785
        Component.onCompleted: Notifications.InputDisabler.makeTransparentForInput(this)

        contentItem: Components.NotificationHeader {
            modelInterface: delegateRoot.modelInterface
        }
    }

    // Horizontal timeout indicator
    Item {
        Layout.fillWidth: true
        Layout.row: 1
        Layout.columnSpan: delegateRoot.__firstColumn + 2
        // Hug the top, left, and right
        Layout.topMargin: -((delegateRoot.rowSpacing * 2) + height)
        Layout.leftMargin: -delegateRoot.modelInterface.popupLeftPadding
        Layout.rightMargin: -delegateRoot.modelInterface.popupRightPadding
        implicitHeight: 2
        implicitWidth: -1
        // NG: the time left is a ring round the close button now (HeadingButtons); the line is kept out of sight, its
        // place in the grid with it
        visible: false

        Rectangle {
            readonly property real completionFraction: {
                if (delegateRoot.modelInterface.timeout === 0) {
                    return 0
                }

                return delegateRoot.modelInterface.remainingTime / delegateRoot.modelInterface.timeout
            }

            height: parent.height
            width: Math.round(parent.width * completionFraction)
            anchors.left: parent.left

            color: Kirigami.Theme.highlightColor
        }
    }

    Rectangle {
        id: criticalNotificationIndicator
        Layout.fillHeight: true
        Layout.leftMargin: Layout.mirrored ? 0 : -delegateRoot.modelInterface.popupLeftPadding
        Layout.rightMargin: Layout.mirrored ? -delegateRoot.modelInterface.popupRightPadding : 0
        Layout.topMargin: -delegateRoot.rowSpacing
        Layout.bottomMargin: -delegateRoot.rowSpacing
        Layout.rowSpan: 3

        implicitWidth: 4
        height: parent.height
        color: Kirigami.Theme.neutralTextColor
        visible: delegateRoot.modelInterface.urgency === NotificationManager.Notifications.CriticalUrgency
    }

    Components.Summary {
        id: summary
        // Base layout intentionally has no row spacing, so add top padding here when needed
        Layout.topMargin: delegateRoot.hasBodyText || icon.visible ? Kirigami.Units.smallSpacing : 0
        Layout.leftMargin: delegateRoot.ngInset
        Layout.rightMargin: icon.visible || ngPercentage.visible ? 0 : delegateRoot.ngInset
        Layout.fillWidth: true
        Layout.row: 2
        Layout.column: delegateRoot.__firstColumn
        Layout.columnSpan: icon.visible || ngPercentage.visible ? 1 : 2
        level: delegateRoot.ngBigJob ? 1 : 4
        // (Breeze NG gives titles the accent, if he wants it so: dark or light enough for this glass)
        color: Notifications.NgLook.readable(Kirigami.Theme.textColor)
        modelInterface: delegateRoot.modelInterface

        KQuickControlsAddons.MouseEventListener {
            anchors.fill: parent
            visible: delegateRoot.modelInterface.hasDefaultAction && !delegateRoot.hasBodyText
            onClicked: delegateRoot.modelInterface.defaultActionInvoked();
        }
    }

    PlasmaComponents3.Label {
        id: ngPercentage
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.rightMargin: delegateRoot.ngInset
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        Layout.row: 2
        Layout.column: delegateRoot.__firstColumn + 1
        visible: delegateRoot.ngBigJob && !icon.visible && delegateRoot.modelInterface.percentage > 0
        text: i18ndc("plasma_applet_org.kde.plasma.notifications", "Percentage of a job", "%1%", delegateRoot.modelInterface.percentage || "0")
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2
        font.weight: Font.Bold
        // (the text's own colour: in the accent on the accent-tinted popup it was hardly read, "la percentuale non si
        // legge con il colore così", 2026-12-20)
        color: Kirigami.Theme.textColor
        textFormat: Text.PlainText
    }

    Components.Icon {
        id: icon
        // Base layout intentionally has no row spacing, so add top padding here
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.rightMargin: delegateRoot.ngInset
        Layout.row: 2
        Layout.column: delegateRoot.__firstColumn + 1
        Layout.rowSpan: 2
        modelInterface: delegateRoot.modelInterface
    }

    KQuickControlsAddons.MouseEventListener {
        // Base layout intentionally has no row spacing, so add top padding here when needed
        Layout.topMargin: summary.visible ? 0 : Kirigami.Units.smallSpacing
        Layout.leftMargin: delegateRoot.ngInset
        Layout.rightMargin: icon.visible ? 0 : delegateRoot.ngInset
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.row: summary.visible ? 3 : 2
        Layout.column: delegateRoot.__firstColumn
        Layout.columnSpan: icon.visible ? 1 : 2
        Layout.maximumHeight: Kirigami.Units.gridUnit * delegateRoot.modelInterface.maximumLineCount
        // The body doesn't need to influence the implicit width in any way, this avoids a binding loop
        implicitWidth: -1
        implicitHeight: scroll.implicitHeight
        visible: delegateRoot.hasBodyText
        onClicked: {
            if (delegateRoot.modelInterface.hasDefaultAction && !delegateRoot.hoveredLink) {
                delegateRoot.modelInterface.defaultActionInvoked();
            }
        }
        PlasmaComponents3.ScrollView {
            id: scroll
            anchors.fill: parent
            contentWidth: bodyLabel.width

            // This avoids a binding loop
            PlasmaComponents3.ScrollBar.vertical.visible: delegateRoot.modelInterface.maximumLineCount > 0 && bodyLabel.implicitHeight > parent.Layout.maximumHeight
            PlasmaComponents3.ScrollBar.horizontal.visible: false

            Components.Body {
                id: bodyLabel
                width: scroll.width - scroll.PlasmaComponents3.ScrollBar.vertical.width
                modelInterface: delegateRoot.modelInterface
                Accessible.ignored: true // ignore HTML body in favor of Accessible.description on delegateRoot
            }
        }
    }

    Components.FooterLoader {
        id: footerLoader
        Layout.fillWidth: true
        Layout.leftMargin: delegateRoot.ngInset
        Layout.rightMargin: delegateRoot.ngInset
        Layout.row: 4
        Layout.column: delegateRoot.__firstColumn
        Layout.columnSpan: 2
        modelInterface: delegateRoot.modelInterface
        iconContainerItem: icon
    }
}

