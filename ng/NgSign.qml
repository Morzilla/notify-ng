/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// A small picture of the two ways of the column: a screen with the column over a window, or beside a narrower one.

import QtQuick

Item {
    id: sign

    property bool reserves: false
    property color ink
    property color fill: ink
    readonly property real line: Math.max(1, Math.round(width / 40))
    // (at the side the column is on)
    property bool mirrored: false

    implicitWidth: 20
    implicitHeight: Math.round(implicitWidth * 0.7)
    transform: Scale {
        origin.x: sign.width / 2
        xScale: sign.mirrored ? -1 : 1
    }

    Rectangle {
        anchors.fill: parent
        radius: height * 0.22
        color: "transparent"
        border.width: sign.line
        border.color: sign.ink
    }
    // the window
    Rectangle {
        readonly property real gap: sign.line * 2
        x: gap
        y: gap
        width: (sign.reserves ? column.x - gap : sign.width - gap) - x
        height: sign.height - 2 * gap
        radius: sign.height * 0.1
        color: Qt.alpha(sign.ink, 0.3)
    }
    Rectangle {
        id: column
        x: Math.round(sign.width * 0.6)
        y: sign.reserves ? sign.line * 2 : 0
        width: sign.width - x - (sign.reserves ? sign.line * 2 : 0)
        height: sign.height - 2 * y
        radius: sign.height * (sign.reserves ? 0.1 : 0.22)
        color: sign.fill
    }
}
