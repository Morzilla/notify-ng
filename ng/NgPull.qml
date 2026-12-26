/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Over the picture of a file: it can be pulled out of the column, into a folder or a program. A click is a click on its entry.

import QtQuick
import plasma.applet.org.morzilla.ngnotify

MouseArea {
    id: pull

    // (its `page`)
    required property Item owner
    property url url
    // of one of the clipboard's: it is pulled out as a picture, not as Klipper's own file
    property string uuid
    property point begun
    property bool gone: false

    anchors.fill: parent
    enabled: url.toString().length > 0
    acceptedButtons: Qt.LeftButton
    cursorShape: Qt.OpenHandCursor
    // (the list must not take it for a scroll)
    preventStealing: true
    onPressed: mouse => {
        begun = Qt.point(mouse.x, mouse.y);
        gone = false;
    }
    onPositionChanged: mouse => {
        if (pressed && !gone && Math.hypot(mouse.x - begun.x, mouse.y - begun.y) >= Application.styleHints.startDragDistance) {
            gone = true;
            if (uuid) {
                NgClips.drag(parent, uuid, url);
                return;
            }
            parent.grabToImage(result => {
                DragHelper.startDrag(pull.owner.page, pull.url, result.image);
            }, Qt.size(NgLook.px(168), NgLook.px(168) * height / width));
        }
    }
}
