/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Where a list goes on it fades out instead of being cut: the more, the more there is beyond that edge. This is what of it is seen,
// for its layer.

import QtQuick
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: edges

    required property Flickable list
    // how long the list really is (the empty room that keeps an entry in its place is nothing that goes on)
    required property real length
    // (short above: the title of an entry that is kept still right under the heading must stay readable)
    readonly property real fadeTop: NgLook.px(16)
    readonly property real fadeFoot: NgLook.px(30)
    readonly property real above: Math.max(0, Math.min(1, (list.contentY - list.originY) / fadeTop))
    readonly property real below: Math.max(0, Math.min(1, (length - (list.contentY - list.originY) - list.height) / fadeFoot))
    // (drawn in software there are no effects: the list would not be there at all)
    readonly property bool needed: (above > 0 || below > 0) && GraphicsInfo.api !== GraphicsInfo.Software

    anchors.fill: list
    visible: false
    layer.enabled: needed
    function part(long: real): real {
        return height > 0 ? Math.min(0.5, long / height) : 0;
    }
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha("black", 1 - edges.above) }
        GradientStop { position: edges.part(edges.fadeTop); color: "black" }
        GradientStop { position: 1 - edges.part(edges.fadeFoot); color: "black" }
        GradientStop { position: 1; color: Qt.alpha("black", 1 - edges.below) }
    }
}
