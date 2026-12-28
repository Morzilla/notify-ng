/*
    SPDX-FileCopyrightText: 2018-2019 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

// The bell in the panel, as large as the icons of the system tray: how many new things there are, a ring for what is being
// copied, the bell struck out while "do not disturb" is on.

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import plasma.applet.org.morzilla.ngnotify as Notifications

PlasmaCore.ToolTipArea {
    id: bell

    property int count: 0
    // something to solve that is not new any more
    property bool waiting: false
    property int jobs: 0
    property int percentage: 0
    property bool hushed: false
    property bool open: false
    property string spoken
    // what the tooltip says
    property string title
    property string details
    // (with the keyboard)
    signal toggled(bool keyed)
    readonly property bool containsMouse: mouse.containsMouse

    location: Plasmoid.location
    active: !open
    mainText: title
    subText: details
    textFormat: Text.PlainText

    readonly property bool upright: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool lying: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
    // (the tray's own size, and less in a thin panel)
    readonly property int side: upright || lying ? Math.min(Kirigami.Units.iconSizes.smallMedium, upright ? width : height) : Kirigami.Units.iconSizes.roundedIconSize(Math.min(width, height))
    readonly property int room: side + 2 * Kirigami.Units.smallSpacing + 2
    readonly property color ink: Kirigami.Theme.textColor
    readonly property bool dark: Notifications.NgLook.light(ink) > Notifications.NgLook.light(Kirigami.Theme.backgroundColor)

    Layout.minimumWidth: lying ? room : Kirigami.Units.iconSizes.small
    Layout.maximumWidth: lying ? room : Infinity
    Layout.minimumHeight: upright ? room : Kirigami.Units.iconSizes.small
    Layout.maximumHeight: upright ? room : Infinity

    MouseArea {
        id: mouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: bell.spoken
        Accessible.onPressAction: bell.toggled(true)
        Keys.onPressed: event => {
            if ([Qt.Key_Space, Qt.Key_Enter, Qt.Key_Return, Qt.Key_Select].includes(event.key)) {
                bell.toggled(true);
                event.accepted = true;
            }
        }

        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                Notifications.Globals.toggleDoNotDisturbMode();
            } else {
                bell.toggled(false);
            }
        }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width, bell.side + 10)
        height: Math.min(parent.height, bell.side + 10)
        radius: height / 3
        color: Qt.alpha(bell.ink, bell.open ? 0.16 : 0.08)
        border.width: mouse.activeFocus ? 2 : 0
        border.color: bell.ink
        visible: bell.open || bell.containsMouse || mouse.activeFocus
    }

    Item {
        id: picture
        anchors.centerIn: parent
        width: bell.side
        height: width

        Kirigami.Icon {
            id: icon
            anchors.fill: parent
            // (inside the ring there is less room)
            anchors.margins: ring.visible ? Math.round(bell.side * 0.12) : 0
            source: bell.hushed ? "notifications-disabled-symbolic" : bell.count > 0 ? "notification-active-symbolic" : "notification-inactive-symbolic"
            active: bell.containsMouse
            roundToIconSize: false
        }

        Shape {
            id: ring
            anchors.fill: parent
            visible: bell.jobs > 0
            preferredRendererType: Shape.CurveRenderer
            readonly property real thickness: Math.max(1.5, width / 13)
            ShapePath {
                strokeWidth: ring.thickness
                strokeColor: Qt.alpha(bell.ink, 0.25)
                fillColor: "transparent"
                PathAngleArc {
                    centerX: ring.width / 2
                    centerY: ring.height / 2
                    radiusX: (ring.width - ring.thickness) / 2
                    radiusY: radiusX
                    startAngle: -90
                    sweepAngle: 360
                }
            }
            ShapePath {
                strokeWidth: ring.thickness
                strokeColor: Notifications.NgLook.firstOf(Kirigami.Theme.highlightColor)
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: ring.width / 2
                    centerY: ring.height / 2
                    radiusX: (ring.width - ring.thickness) / 2
                    radiusY: radiusX
                    startAngle: -90
                    sweepAngle: 3.6 * Math.max(3, Math.min(100, bell.percentage))
                }
            }
        }

        // How many; without a number something that still waits
        Rectangle {
            id: badge
            readonly property bool number: bell.count > 0
            visible: number || bell.waiting
            height: number ? Math.round(bell.side * 0.62) : Math.round(bell.side * 0.34)
            width: Math.max(height, number ? Math.ceil(digits.implicitWidth + height * 0.5) : 0)
            radius: height / 2
            x: Math.round(parent.width * 0.78 - width / 2)
            y: Math.round(-height * 0.22)
            color: bell.dark ? "#f4ad6b" : "#b85f14"
            // (dark enough under white digits in every accent)
            gradient: number ? plate : null
            Gradient {
                id: plate
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Notifications.NgLook.plateOf(Kirigami.Theme.highlightColor)
                }
                GradientStop {
                    position: 1
                    color: Notifications.NgLook.plateEndOf(Kirigami.Theme.highlightColor)
                }
            }
            Text {
                id: digits
                anchors.centerIn: parent
                visible: badge.number
                text: bell.count > 99 ? "99+" : bell.count
                color: "white"
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: Math.max(8, Math.round(badge.height * 0.74))
                font.weight: Font.DemiBold
                textFormat: Text.PlainText
            }
        }
    }

    // Something new: it swings once
    onCountChanged: {
        if (count > last && !hushed && Kirigami.Units.longDuration > 1) {
            swing.restart();
        }
        last = count;
    }
    property int last: 0
    SequentialAnimation {
        id: swing
        RotationAnimation {
            target: icon
            to: 22
            duration: Kirigami.Units.longDuration
            easing.type: Easing.InOutQuad
        }
        RotationAnimation {
            target: icon
            to: -22
            duration: Kirigami.Units.longDuration * 2
            easing.type: Easing.InOutQuad
        }
        RotationAnimation {
            target: icon
            to: 0
            duration: Kirigami.Units.longDuration
            easing.type: Easing.InOutQuad
        }
    }
}
