/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What stays of the notifications, and for how long.

import QtQuick
import QtQuick.Layouts
import plasma.applet.org.morzilla.ngnotify

ColumnLayout {
    id: keep

    signal finished

    readonly property var rules: NgHistory.rules
    spacing: NgLook.px(16)

    function enter() {
        back.forceActiveFocus(Qt.OtherFocusReason);
    }

    component Choice: ColumnLayout {
        id: choice
        property string title
        property string hint
        property string rule
        property var options: []
        Layout.fillWidth: true
        spacing: NgLook.px(7)
        NgLabel {
            Layout.fillWidth: true
            text: choice.title
            font.weight: Font.DemiBold
        }
        NgLabel {
            Layout.fillWidth: true
            Layout.topMargin: -NgLook.px(6)
            small: true
            text: choice.hint
            wrapMode: Text.Wrap
            maximumLineCount: 3
        }
        Flow {
            Layout.fillWidth: true
            enabled: NgHistory.there
            spacing: NgLook.px(6)
            Repeater {
                model: choice.options.length
                delegate: NgButton {
                    required property int index
                    readonly property var option: choice.options[index]
                    text: option.label
                    strong: keep.rules[choice.rule] === option.value
                    checkable: true
                    checked: strong
                    autoExclusive: true
                    Accessible.role: Accessible.RadioButton
                    onClicked: NgHistory.setRule(choice.rule, option.value)
                }
            }
        }
    }
    component Toggle: RowLayout {
        id: toggle
        property string title
        property string hint
        property string rule
        Layout.fillWidth: true
        spacing: NgLook.px(12)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: NgLook.px(1)
            NgLabel {
                Layout.fillWidth: true
                text: toggle.title
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 3
            }
            NgLabel {
                Layout.fillWidth: true
                small: true
                text: toggle.hint
                wrapMode: Text.Wrap
                maximumLineCount: 3
            }
        }
        NgSwitch {
            text: toggle.title
            enabled: NgHistory.there
            checked: !!keep.rules[toggle.rule]
            onToggled: {
                NgHistory.setRule(toggle.rule, checked);
                checked = Qt.binding(() => !!keep.rules[toggle.rule]);
            }
        }
    }

    RowLayout {
        spacing: NgLook.px(8)
        NgButton {
            id: back
            round: true
            bare: true
            symbol: "go-previous-symbolic"
            text: NgHistory.t("Back", "Indietro")
            onClicked: keep.finished()
        }
        NgLabel {
            Layout.fillWidth: true
            text: NgHistory.t("What is kept, and for how long", "Che cosa resta, e per quanto")
            font.weight: Font.DemiBold
            font.pixelSize: NgLook.px(14)
        }
    }
    NgLabel {
        Layout.fillWidth: true
        visible: !NgHistory.there
        text: NgHistory.t("The history on the disk is not running: only what arrived since the login is here.", "La cronologia su disco non è attiva: qui c’è solo quello che è arrivato da quando hai fatto l’accesso.")
        color: NgLook.amber
        wrapMode: Text.Wrap
        maximumLineCount: 3
    }
    Choice {
        title: NgHistory.t("Keep the memories", "Tieni i ricordi")
        hint: NgHistory.t("At most 500, then the oldest go.", "Al massimo 500, poi i più vecchi vanno via.")
        rule: "days"
        options: [{ label: NgHistory.t("1 day", "1 giorno"), value: 1 }, { label: NgHistory.t("14 days", "14 giorni"), value: 14 }, { label: NgHistory.t("30 days", "30 giorni"), value: 30 }]
    }
    Choice {
        title: NgHistory.t("Keep what is solved", "Tieni i risolti")
        hint: NgHistory.t("Then they are memories like the others.", "Poi diventano ricordi come gli altri.")
        rule: "solvedHours"
        options: [{ label: NgHistory.t("1 hour", "1 ora"), value: 1 }, { label: NgHistory.t("1 day", "1 giorno"), value: 24 }, { label: NgHistory.t("Until I remove them", "Li tolgo io"), value: 0 }]
    }
    Toggle {
        title: NgHistory.t("Keep the text of messages", "Conserva il testo dei messaggi")
        hint: NgHistory.t("Off, only the program and the time are written to the disk. For chats, mail, web sites and the phone.", "Se è spento, sul disco restano solo il programma e l’ora. Vale per chat, posta, siti web e telefono.")
        rule: "keepText"
    }
    Choice {
        // (with the text of all of them kept there is nothing to choose)
        visible: !keep.rules.keepText
        title: NgHistory.t("Messages you pin or put off", "Messaggi fissati o rimandati")
        hint: NgHistory.t("With the text, you find them whole after a restart too. Login codes are never written.", "Con il testo li ritrovi interi anche dopo un riavvio. I codici di accesso non si scrivono mai.")
        rule: "keepChosen"
        options: [{ label: NgHistory.t("With the text", "Con il testo"), value: "yes" }, { label: NgHistory.t("Without the text", "Senza testo"), value: "no" }]
    }
    Toggle {
        title: NgHistory.t("Keep what comes during “Do not disturb”", "Tieni quello che arriva durante “Non disturbare”")
        hint: NgHistory.t("You find it here afterwards.", "Lo trovi qui quando finisce.")
        rule: "keepSilent"
    }
}
