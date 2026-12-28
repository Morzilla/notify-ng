/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The field for the search, in the place of the heading.

import QtQuick
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: search

    property alias text: field.text
    signal asked(string words)
    signal ended
    // down to what was found
    signal down

    function enter() {
        field.forceActiveFocus(Qt.ShortcutFocusReason);
        field.selectAll();
    }

    implicitHeight: NgLook.px(34)
    radius: height / 2
    color: NgLook.control
    border.width: 1
    border.color: field.activeFocus ? NgLook.chosenEdge : NgLook.keyRim

    Kirigami.Icon {
        id: lens
        x: NgLook.px(12)
        anchors.verticalCenter: parent.verticalCenter
        width: NgLook.px(16)
        height: width
        source: NgHistory.sign("sign-search")
        isMask: true
        color: NgLook.soft
        roundToIconSize: false
    }
    TextInput {
        id: field
        anchors {
            fill: parent
            leftMargin: NgLook.px(36)
            rightMargin: NgLook.px(38)
        }
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        color: NgLook.ink
        selectionColor: NgLook.plateFirst
        selectedTextColor: "white"
        font.family: NgLook.family
        font.pixelSize: NgLook.px(13)
        activeFocusOnTab: true
        maximumLength: 200
        Accessible.role: Accessible.EditableText
        Accessible.name: hint.text
        onTextEdited: soon.restart()
        function now() {
            soon.stop();
            search.asked(text);
        }
        Keys.onDownPressed: {
            now();
            search.down();
        }
        onAccepted: {
            now();
            search.down();
        }
        Keys.onEscapePressed: search.ended()
        // (not with every letter)
        Timer {
            id: soon
            interval: 140
            onTriggered: search.asked(field.text)
        }
        NgLabel {
            id: hint
            anchors.fill: parent
            color: NgLook.soft
            visible: field.text.length === 0 && field.preeditText.length === 0
            text: NgHistory.t("Search the notifications", "Cerca nelle notifiche")
        }
    }
    NgButton {
        round: true
        bare: true
        anchors {
            right: parent.right
            rightMargin: NgLook.px(1)
            verticalCenter: parent.verticalCenter
        }
        symbol: "window-close-symbolic"
        text: NgHistory.t("Close the search", "Chiudi la ricerca")
        onClicked: search.ended()
    }
}
