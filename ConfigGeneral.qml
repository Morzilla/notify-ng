/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify as Notifications

KCM.SimpleKCM {
    id: root

    // (under the heading, and as far from the other edge)
    leftPadding: Kirigami.Units.gridUnit
    rightPadding: leftPadding

    property bool cfg_reserve
    // (the dialog also hands over what has no control here)
    property bool cfg_reserveDefault
    property bool cfg_open
    property bool cfg_openDefault

    readonly property bool dark: Notifications.NgLook.light(Kirigami.Theme.textColor) > Notifications.NgLook.light(Kirigami.Theme.backgroundColor)

    // (as bright to the eye in every accent: the highlight itself can be hardly lighter, or darker, than the ground)
    readonly property color base: Kirigami.Theme.highlightColor
    readonly property color accent: shade(Notifications.NgLook.hueOf(base))
    readonly property color second: shade(Notifications.NgLook.otherHue(Notifications.NgLook.hueOf(base), 0.17))
    // white with a tenth of the accent in it
    readonly property color frost: Notifications.NgLook.mix(Qt.rgba(1, 1, 1, 1), Qt.hsla(Notifications.NgLook.hueOf(base), Notifications.NgLook.fillOf(base), 0.52, 1), 0.9)
    readonly property color tray: dark ? Qt.hsla(Notifications.NgLook.hueOf(base), Notifications.NgLook.fillOf(base), 0.92, 0.07) : Qt.alpha(frost, 0.5)

    function shade(hue: real): color {
        return Notifications.NgLook.lit(hue, Notifications.NgLook.fillOf(base), dark ? 0.45 : 0.17, 1);
    }

    function t(english: string, italian: string): string {
        return Notifications.NgHistory.t(english, italian);
    }

    component Tray: Rectangle {
        radius: Kirigami.Units.gridUnit
        color: root.tray
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, root.dark ? 0.14 : 0.1)
    }

    // One of the two ways, with its picture
    component Way: T.RadioButton {
        id: way
        required property bool reserves
        required property string note
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        implicitHeight: words.implicitHeight + 2 * Kirigami.Units.gridUnit
        hoverEnabled: true
        checked: root.cfg_reserve === reserves
        onClicked: root.cfg_reserve = reserves
        Accessible.name: text
        Accessible.description: note
        background: Tray {
            color: way.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.1) : root.tray
            gradient: way.checked ? chosen : null
            Gradient {
                id: chosen
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.alpha(root.accent, 0.2)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(root.second, 0.2)
                }
            }
            border.width: way.checked || way.visualFocus ? 2 : 1
            border.color: way.visualFocus ? Kirigami.Theme.textColor : way.checked ? root.accent : Qt.alpha(Kirigami.Theme.textColor, root.dark ? 0.14 : 0.1)
        }
        contentItem: Item {
            ColumnLayout {
                id: words
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: Kirigami.Units.gridUnit
                }
                spacing: Kirigami.Units.smallSpacing
                Notifications.NgSign {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: Kirigami.Units.largeSpacing
                    reserves: way.reserves
                    implicitWidth: Kirigami.Units.gridUnit * 6
                    ink: way.checked ? Kirigami.Theme.textColor : Qt.alpha(Kirigami.Theme.textColor, 0.6)
                    fill: way.checked ? root.accent : Qt.alpha(Kirigami.Theme.textColor, 0.45)
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: way.text
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: way.note
                    font: Kirigami.Theme.smallFont
                    opacity: 0.85
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing * 1.5

        QQC2.Label {
            Layout.fillWidth: true
            text: root.t("When the column is open", "Quando la colonna è aperta")
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            Way {
                reserves: false
                text: root.t("Over the windows", "Sopra le finestre")
                note: root.t("No window moves. It closes with a click elsewhere, or with Esc.", "Nessuna finestra si sposta. Si chiude con un clic fuori o con Esc.")
            }
            Way {
                reserves: true
                text: root.t("Narrows the desktop", "Restringe il desktop")
                note: root.t("Maximized windows leave it its room, and take it back when it closes. It stays open until you close it, also at the next login.", "Le finestre massimizzate le lasciano il posto e lo riprendono quando si chiude. Resta aperta finché non la chiudi, anche al prossimo accesso.")
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: root.t("The same choice is at the top of the column.", "La stessa scelta è in cima alla colonna.")
            font: Kirigami.Theme.smallFont
            opacity: 0.85
            wrapMode: Text.Wrap
        }

        Tray {
            Layout.fillWidth: true
            implicitHeight: row.implicitHeight + Kirigami.Units.gridUnit * 1.6
            RowLayout {
                id: row
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    margins: Kirigami.Units.gridUnit
                }
                spacing: Kirigami.Units.largeSpacing
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: root.t("Popups, sounds and programs", "Avvisi a comparsa, suoni e programmi")
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: root.t("In the settings of the system", "Nelle impostazioni del sistema")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.85
                        wrapMode: Text.Wrap
                    }
                }
                QQC2.Button {
                    icon.name: "configure"
                    text: root.t("Open…", "Apri…")
                    Accessible.description: root.t("The notification settings of the system", "Le impostazioni delle notifiche del sistema")
                    onClicked: Notifications.NgHistory.openPage("kcm_ngnotifications", "kcm_notifications")
                }
            }
        }
    }
}
