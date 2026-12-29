/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The free edge of the column: pulled, it makes the column wider or narrower. A double click gives back the width it had.

import QtQuick
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

MouseArea {
    id: grip

    required property ColumnWindow frame
    // how wide he wants it by now
    property real place: 0
    property bool fresh: false
    property bool stepped: false
    property real from: 0

    signal asked(real breadth)
    signal finished
    signal resetRequested

    width: NgLook.px(8)
    x: frame.onLeft ? frame.width - width : 0
    hoverEnabled: true
    preventStealing: true
    cursorShape: Qt.SplitHCursor
    Accessible.ignored: true

    PointerSteps {
        id: steps
        active: grip.pressed
        onStepped: dx => {
            grip.place += grip.frame.onLeft ? dx : -dx;
            grip.fresh = true;
            grip.stepped = true;
        }
    }
    onPressed: mouse => {
        from = mouse.x;
        stepped = false;
        place = frame.breadth;
        fresh = false;
        frame.pulled = true;
    }
    onReleased: mouse => {
        // (a pointer that tells only its place, as in a virtual machine: the window has not moved, so that place is good)
        if (!stepped && Math.abs(mouse.x - from) > 2) {
            place += frame.onLeft ? mouse.x - from : from - mouse.x;
            fresh = true;
        }
        end();
    }
    onCanceled: end()
    function end() {
        if (fresh) {
            asked(place);
        }
        fresh = false;
        frame.pulled = false;
        finished();
    }
    onDoubleClicked: resetRequested()
    // (one width at a time)
    Timer {
        running: grip.pressed
        repeat: true
        interval: 16
        onTriggered: if (grip.fresh && grip.frame.width === grip.frame.breadth) {
            grip.fresh = false;
            grip.asked(grip.place);
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: grip.frame.onLeft ? parent.width - width - NgLook.px(2) : NgLook.px(2)
        width: NgLook.px(3)
        height: NgLook.px(56)
        radius: width / 2
        color: NgLook.accent
        opacity: grip.pressed ? 0.9 : grip.containsMouse ? 0.55 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Kirigami.Units.shortDuration
            }
        }
    }
}
