/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The field to answer a message. What is half written is kept by the page: it is there again when the entry is made anew.

import QtQuick
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: reply

    // (its `entry` and its `page`)
    required property Item owner
    readonly property string draft: owner.entry.draft ?? ""
    readonly property bool typing: field.activeFocus

    implicitHeight: NgLook.px(34)
    radius: height / 2
    color: NgLook.control
    border.width: 1
    border.color: field.activeFocus ? NgLook.chosenEdge : NgLook.keyRim

    TextInput {
        id: field
        anchors {
            fill: parent
            leftMargin: NgLook.px(14)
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
        Accessible.name: hint.text
        Component.onCompleted: text = reply.owner.page.drafts[reply.draft] ?? ""
        onTextEdited: keep()
        function keep() {
            if (text.length > 0) {
                reply.owner.page.drafts[reply.draft] = text;
            } else {
                delete reply.owner.page.drafts[reply.draft];
            }
        }
        function say() {
            if (text.trim().length > 0) {
                const words = text;
                text = "";
                keep();
                reply.owner.page.reply(reply.owner.entry, words);
            }
        }
        onAccepted: say()
        // (Enter is for the field alone, not for the entry it is in)
        Keys.onReturnPressed: say()
        Keys.onEnterPressed: say()
        Keys.onEscapePressed: event => {
            event.accepted = text.length > 0;
            text = "";
            keep();
        }
        NgLabel {
            id: hint
            anchors.fill: parent
            small: true
            visible: field.text.length === 0 && field.preeditText.length === 0
            text: reply.owner.entry.reply || NgHistory.t("Reply", "Rispondi")
        }
    }
    NgButton {
        round: true
        bare: true
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        enabled: field.text.trim().length > 0
        symbol: "document-send-symbolic"
        text: NgHistory.t("Send", "Invia")
        onClicked: field.say()
    }
}
