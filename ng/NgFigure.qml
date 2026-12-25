/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// A number with its unit, as large as one asks: the picture of an entry that is followed.

import QtQuick
import plasma.applet.org.kde.plasma.notifications

Row {
    id: figure

    property string value
    property string unit
    property real size: 26
    property color tint: NgLook.ink

    spacing: NgLook.px(2)
    Accessible.role: Accessible.StaticText
    Accessible.name: value + (unit === "%" || unit === "" ? unit : " " + unit)

    NgLabel {
        id: number
        text: figure.value
        color: figure.tint
        font.pixelSize: NgLook.px(figure.size)
        font.weight: Font.Medium
        font.letterSpacing: -NgLook.px(figure.size) / 50
        font.features: ({ "tnum": 1 })
        elide: Text.ElideNone
        Accessible.ignored: true
    }
    NgLabel {
        anchors.baseline: number.baseline
        visible: text.length > 0
        text: figure.unit
        color: figure.tint
        font.pixelSize: NgLook.px(Math.max(11, figure.size * 0.55))
        font.weight: Font.Medium
        elide: Text.ElideNone
        Accessible.ignored: true
    }
}
