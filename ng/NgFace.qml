/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The picture that came with a message, or the program's icon in a disc.

import QtQuick
import org.kde.kirigami as Kirigami
import plasma.applet.org.kde.plasma.notifications

Item {
    id: face

    required property var entry
    property real size: 34

    implicitWidth: NgLook.px(size)
    implicitHeight: NgLook.px(size)

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        visible: !face.entry.face
        color: NgLook.control
        border.width: 1
        border.color: NgLook.rim
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: parent.width * (face.entry.face ? 1 : 0.56)
        height: width
        source: face.entry.face || face.entry.icon || "preferences-desktop-notification-symbolic"
        fallback: "preferences-desktop-notification-symbolic"
        roundToIconSize: false
    }
}
