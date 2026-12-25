/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What was just done, for a few seconds, with "Undo" where it can be undone.

import QtQuick
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: toast

    property string text
    property string sign: "sign-clear"
    // what "Undo" does (none: it cannot be undone), and what is done for good when the time is over
    property var back: null
    property var then: null
    readonly property bool shown: text.length > 0

    // @p undo and @p done: functions, or null
    function say(words: string, what: string, undo, done) {
        finish();
        text = words;
        sign = what;
        back = undo ?? null;
        then = done ?? null;
        time.restart();
        Accessible.announce(undo ? words + ". " + NgHistory.t("Undo: Ctrl+Z", "Annulla: Ctrl+Z") : words);
    }
    function undo() {
        const its = back;
        then = null;
        back = null;
        text = "";
        time.stop();
        its?.();
    }
    // it is over: also when the column closes, or when something else is done
    function finish() {
        const its = then;
        then = null;
        back = null;
        text = "";
        time.stop();
        its?.();
    }

    visible: shown
    implicitHeight: NgLook.px(42)
    radius: height / 2
    border.width: 1
    border.color: NgLook.rim
    gradient: Gradient {
        GradientStop {
            position: 0
            color: NgLook.popFirst
        }
        GradientStop {
            position: 1
            color: NgLook.popSecond
        }
    }
    Accessible.role: Accessible.AlertMessage
    Accessible.name: text

    // (with the pointer or the keyboard on it, it waits)
    HoverHandler {
        id: over
    }
    readonly property bool held: over.hovered || button.activeFocus
    onHeldChanged: if (shown) {
        if (held) {
            time.stop();
        } else {
            time.restart();
        }
    }
    Timer {
        id: time
        interval: 7000
        onTriggered: toast.finish()
    }
    Kirigami.Icon {
        id: icon
        x: NgLook.px(14)
        anchors.verticalCenter: parent.verticalCenter
        width: NgLook.px(16)
        height: width
        source: NgHistory.sign(toast.sign)
        isMask: true
        color: NgLook.ink
        roundToIconSize: false
    }
    NgLabel {
        anchors.verticalCenter: parent.verticalCenter
        x: icon.x + icon.width + NgLook.px(9)
        width: (button.visible ? button.x : parent.width - NgLook.px(14)) - x - NgLook.px(6)
        text: toast.text
        wrapMode: Text.Wrap
        maximumLineCount: 2
        lineHeight: 0.9
    }
    NgButton {
        id: button
        anchors.verticalCenter: parent.verticalCenter
        x: parent.width - width - NgLook.px(6)
        visible: !!toast.back
        bare: true
        text: NgHistory.t("Undo", "Annulla")
        hint: "Ctrl+Z"
        onClicked: toast.undo()
    }
}
