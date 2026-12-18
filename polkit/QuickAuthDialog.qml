/*  This file is part of the KDE project
    SPDX-FileCopyrightText: 2021 Aleix Pol Gonzalez <aleixpol@kde.org>
    SPDX-FileCopyrightText: 2023 Devin Lin <devin@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami 2.19 as Kirigami
import org.kde.polkitkde 1.0

Kirigami.AbstractApplicationWindow {
    id: root
    title: i18n("Authentication Required")

    maximumHeight: intendedWindowHeight
    minimumHeight: intendedWindowHeight
    minimumWidth: intendedWindowWidth
    maximumWidth: intendedWindowWidth
    width: intendedWindowWidth
    height: intendedWindowHeight

    property alias password: passwordField.text
    property alias inlineMessageType: inlineMessage.type
    property alias inlineMessageText: inlineMessage.text
    property alias inlineMessageIcon: inlineMessage.icon

    property alias identitiesModel: identitiesSwitchButton.model
    property alias identitiesCurrentIndex: identitiesSwitchButton.currentIndex
    property alias selectedIdentity: identitiesSwitchButton.currentValue

    property bool waitingForAuthentication: false

    // passed in by QuickAuthDialog.cpp
    property string mainText
    property string subtitle
    property string descriptionString
    property string descriptionActionId
    property string descriptionVendorName
    property string descriptionVendorUrl

    signal accept()
    signal reject()
    signal userSelected()

    onSelectedIdentityChanged: userSelected()

    onAccept: {
        waitingForAuthentication = true;
        // disable password field while password is being checked
        if (passwordField.text !== "") {
            passwordField.enabled = false;
        }
    }

    Shortcut {
        sequence: StandardKey.Cancel
        onActivated: root.reject()
    }

    function rejectPassword() {
        passwordField.clear()
        passwordField.enabled = true
        passwordField.focus = true
        waitingForAuthentication = false
        rejectPasswordAnim.start();
    }

    function authenticationFailure() {
        inlineMessage.type = Kirigami.MessageType.Error;
        inlineMessage.text = i18n("Authentication failure, please try again.");
        rejectPassword()
    }

    function request() {
        if (passwordField.text !== "" && waitingForAuthentication) {
            rejectPassword()
        }
    }

    readonly property real intendedWindowWidth: Kirigami.Units.gridUnit * 27
    // HACK: Window doesn't seem to automatically update height from binding, so manually set the height value
    readonly property real intendedWindowHeight: column.implicitHeight + column.anchors.topMargin + column.anchors.bottomMargin;
    onIntendedWindowHeightChanged: {
        minimumHeight = intendedWindowHeight;
        height = intendedWindowHeight;
        maximumHeight = intendedWindowHeight
    }

    onActiveChanged: {
        if (active) {
            // immediately focus on password field when window is focused
            passwordField.forceActiveFocus();
        }
    }

    onVisibleChanged: {
        if (visible) {
            // immediately focus on password field on load
            passwordField.forceActiveFocus();
        } else {
            // reject on close
            root.reject();
        }
    }

    RejectPasswordAnimation {
        id: rejectPasswordAnim
        target: column
    }

    // NG: one card of the window's glass. Who asks and why in a line, the user on a card of its own, the password, and
    // the request's technical name small under it (shown with Details); Authorise in the accent.
    readonly property color accent: Kirigami.Theme.hoverColor

    ColumnLayout {
        id: column
        spacing: Kirigami.Units.largeSpacing * 1.5
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Kirigami.Units.gridUnit * 1.2

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing * 1.5

            Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Kirigami.Units.iconSizes.large
                implicitHeight: implicitWidth
                radius: Kirigami.Units.cornerRadius * 3
                color: Qt.alpha(root.accent, 0.18)
                Kirigami.Icon {
                    anchors.centerIn: parent
                    implicitWidth: Kirigami.Units.iconSizes.smallMedium
                    implicitHeight: implicitWidth
                    source: "object-locked"
                    color: root.accent
                    isMask: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 3
                    text: root.mainText
                    wrapMode: Text.Wrap
                    font.weight: Font.Bold
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.subtitle !== "" ? root.subtitle : root.descriptionString
                    wrapMode: Text.Wrap
                    opacity: 0.75
                }
            }
        }

        // the user: an avatar, the name, and the choice of another when there are several
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: userRow.implicitHeight + Kirigami.Units.largeSpacing * 1.5
            radius: Kirigami.Units.cornerRadius * 2
            color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
            RowLayout {
                id: userRow
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.largeSpacing
                anchors.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.largeSpacing
                Kirigami.Avatar {
                    implicitWidth: Kirigami.Units.iconSizes.medium
                    implicitHeight: implicitWidth
                    name: identitiesSwitchButton.currentDisplay
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: identitiesSwitchButton.currentDisplay
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                SwitchButton {
                    id: identitiesSwitchButton
                    visible: count > 1
                }
            }
        }

        Kirigami.InlineMessage {
            id: inlineMessage
            Layout.fillWidth: true
            showCloseButton: true
            visible: text.length !== 0
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            QQC2.Label {
                text: i18n("Password…").replace("…", "")
                opacity: 0.75
            }
            Kirigami.PasswordField {
                id: passwordField
                Layout.fillWidth: true
                onAccepted: root.accept()
                placeholderText: i18n("Password…")
            }
        }

        // the request's technical name, small (all of it with Details)
        QQC2.Label {
            Layout.fillWidth: true
            visible: !details.checked && root.descriptionActionId !== ""
            text: root.descriptionActionId
            font: Kirigami.Theme.smallFont
            opacity: 0.6
            elide: Text.ElideMiddle
        }

        Kirigami.FormLayout {
            visible: details.checked
            QQC2.Label {
                Kirigami.FormData.label: i18n("Action:")
                text: descriptionString
            }
            QQC2.Label {
                Kirigami.FormData.label: i18n("ID:")
                text: descriptionActionId
            }
            Kirigami.UrlButton {
                Kirigami.FormData.label: i18n("Vendor:")
                text: descriptionVendorName
                url: descriptionVendorUrl
            }
        }

        RowLayout {
            id: passwordRow
            Layout.fillWidth: true
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing * 2

            QQC2.Button {
                id: details
                text: i18n("Details")
                icon.name: "documentinfo"
                flat: true
                checkable: true
                checked: false
            }

            Item {
                Layout.fillWidth: true
            }

            QQC2.Button {
                text: i18n("Cancel")
                icon.name: "dialog-cancel"
                onClicked: root.reject()
            }

            QQC2.Button {
                text: i18n("OK")
                icon.name: "dialog-ok"
                highlighted: true
                onClicked: root.accept()
            }
        }
    }
}
