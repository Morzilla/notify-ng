/*
    SPDX-FileCopyrightText: 2011 Viranch Mehta <viranch.mehta@gmail.com>
    SPDX-FileCopyrightText: 2012 Jacopo De Simoi <wilderkde@gmail.com>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2020 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2022 Harald Sitter <sitter@kde.org>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: LGPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import plasma.applet.org.kde.plasma.devicenotifier

// NG: a device as a card: its icon on a tile of the accent, its name, how much is free with a band of the accent
// (red when nearly full), its actions as pills, the first one (opening it, or removing it safely) in the accent.
// What the last operation says (it can be taken out now, or what went wrong) in a box of its own colour.
Item {
    id: deviceItem

    required property int index

    required property string deviceDescription
    required property string deviceIcon
    required property double deviceFreeSpace
    required property double deviceSize
    required property string deviceFreeSpaceText
    required property string deviceSizeText
    required property bool deviceIsBusy
    required property bool deviceMounted
    required property int deviceState
    required property int deviceOperationResult
    required property string deviceMessage
    required property var deviceActions
    required property var deviceEmblems

    property bool hasMessage: deviceItem.deviceMessage !== ""

    //Shows true whenever the device is idle and present in the system.
    readonly property bool isFree: !deviceItem.deviceIsBusy && deviceItem.deviceState !== StateInfo.NotPresent

    //Shows true whenever the device finished some job
    readonly property bool isOperationFinished: deviceItem.isFree && deviceItem.deviceState !== StateInfo.Idle

    readonly property color accent: Kirigami.Theme.hoverColor
    readonly property bool nearlyFull: deviceItem.deviceFreeSpace > 0 && deviceItem.deviceSize > 0 && deviceItem.deviceFreeSpace / deviceItem.deviceSize <= 0.05

    width: ListView.view ? ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin : implicitWidth
    implicitHeight: card.implicitHeight

    onIsOperationFinishedChanged: {
        if (deviceItem.isOperationFinished) {
            if (deviceItem.deviceOperationResult === 0) {
                devicenotifier.popupIcon = "dialog-ok";
                popupIconTimer.restart();
            } else if (deviceItem.deviceOperationResult !== 0) {
                devicenotifier.popupIcon = "dialog-error";
                popupIconTimer.restart();
            }
        }
    }

    onDeviceStateChanged: {
        if (deviceItem.deviceState === StateInfo.Unmounting) {
            unmountTimer.restart();
        }
    }

    Timer {
        id: unmountTimer
        interval: 1000
        repeat: false
    }

    QQC2.Action {
        id: defaultAction
        icon.name: deviceItem.deviceActions?.defaultActionIcon ?? ""
        text: deviceItem.deviceActions?.defaultActionText ?? ""
        onTriggered: {
            if (deviceItem.deviceMounted) {
                unmountTimer.restart();
            }
            deviceItem.deviceActions.actionTriggered(deviceItem.deviceActions.defaultActionName);
        }
    }

    HoverHandler {
        id: hover
    }

    Rectangle {
        id: card
        anchors.left: parent.left
        anchors.right: parent.right
        implicitHeight: content.implicitHeight + Kirigami.Units.largeSpacing * 2
        radius: Kirigami.Units.cornerRadius * 2
        color: Qt.alpha(Kirigami.Theme.textColor, hover.hovered ? 0.09 : 0.05)
        Behavior on color {
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                Rectangle {
                    implicitWidth: Kirigami.Units.iconSizes.large
                    implicitHeight: implicitWidth
                    radius: Kirigami.Units.cornerRadius * 2
                    color: Qt.alpha(deviceItem.accent, 0.18)
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: implicitWidth
                        source: deviceItem.deviceIcon
                    }
                    PlasmaComponents3.BusyIndicator {
                        anchors.fill: parent
                        visible: deviceItem.deviceIsBusy
                        running: visible
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: deviceItem.deviceDescription
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        wrapMode: Text.WordWrap
                        font: Kirigami.Theme.smallFont
                        opacity: deviceItem.nearlyFull ? 1 : 0.75
                        color: deviceItem.nearlyFull ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                        textFormat: Text.PlainText
                        text: {
                            if (deviceItem.deviceState === StateInfo.Checking) {
                                return i18nc("Translation should be short and mean \'Currently checking the device for filesystem errors\'", "Checking…");
                            } else if (deviceItem.deviceState === StateInfo.Repairing) {
                                return i18nc("Translation should be short and mean \'The storage device contains filesystem errors and is being repaired\'", "Repairing…");
                            } else if (!deviceItem.deviceIsBusy) {
                                if (deviceItem.deviceFreeSpace > 0 && deviceItem.deviceSize > 0) {
                                    return i18nc("@info:status Free disk space", "%1 free of %2", deviceItem.deviceFreeSpaceText, deviceItem.deviceSizeText);
                                }
                                return "";
                            } else if (deviceItem.deviceState === StateInfo.Mounting) {
                                return i18nc("Accessing is a less technical word for Mounting; translation should be short and mean \'Currently mounting this device\'", "Accessing…");
                            } else if (deviceItem.deviceState === StateInfo.Unmounting && unmountTimer.running) {
                                return i18nc("Removing is a less technical word for Unmounting; translation should be short and mean \'Currently unmounting this device\'", "Removing…");
                            } else if (deviceItem.deviceState === StateInfo.Unmounting) {
                                return i18n("Don't unplug yet! Files are still being transferred…");
                            }
                            return "";
                        }
                    }
                }
            }

            // how much is used, in the accent (red when nearly full)
            Item {
                Layout.fillWidth: true
                implicitHeight: 6
                visible: deviceItem.deviceSize > 0 && deviceItem.deviceFreeSpace >= 0 && !deviceItem.deviceIsBusy
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                }
                Rectangle {
                    height: parent.height
                    radius: height / 2
                    width: deviceItem.deviceSize > 0 ? Math.round(parent.width * Math.min(1, Math.max(0, 1 - deviceItem.deviceFreeSpace / deviceItem.deviceSize))) : 0
                    color: deviceItem.nearlyFull ? Kirigami.Theme.negativeTextColor : deviceItem.accent
                }
            }

            // the actions as pills: the default one first, in the accent
            Flow {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: deviceItem.isFree && deviceItem.deviceActions !== undefined

                PlasmaComponents3.Button {
                    id: defaultButton
                    visible: defaultAction.text !== ""
                    action: defaultAction
                    // (the accent behind it, the text dark on it: as the first choice of the notifications NG)
                    background: Rectangle {
                        implicitHeight: Kirigami.Units.gridUnit * 1.9
                        radius: height / 2
                        color: defaultButton.down ? Qt.darker(deviceItem.accent, 1.15) : defaultButton.hovered ? Qt.lighter(deviceItem.accent, 1.08) : deviceItem.accent
                    }
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.Icon {
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: implicitWidth
                            source: defaultAction.icon.name
                            color: "#10213a"
                            isMask: true
                        }
                        PlasmaComponents3.Label {
                            text: defaultAction.text
                            color: "#10213a"
                            font.weight: Font.DemiBold
                            textFormat: Text.PlainText
                        }
                    }
                    leftPadding: Kirigami.Units.largeSpacing
                    rightPadding: Kirigami.Units.largeSpacing
                }

                Repeater {
                    model: deviceItem.deviceActions
                    delegate: PlasmaComponents3.Button {
                        required property var model //TODO rename model roles and split
                        visible: model.Name !== (deviceItem.deviceActions?.defaultActionName ?? "")
                        text: model.Text
                        icon.name: model.Icon
                        onClicked: deviceItem.deviceActions.actionTriggered(model.Name)
                    }
                }
            }

            // what the last operation says: it can be taken out, or what went wrong
            Rectangle {
                Layout.fillWidth: true
                visible: deviceItem.isOperationFinished && deviceItem.hasMessage
                implicitHeight: messageRow.implicitHeight + Kirigami.Units.largeSpacing * 1.5
                radius: Kirigami.Units.cornerRadius * 2
                readonly property color tone: deviceItem.deviceOperationResult === 0 ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.negativeTextColor
                color: Qt.alpha(tone, 0.14)
                RowLayout {
                    id: messageRow
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.largeSpacing
                    anchors.rightMargin: Kirigami.Units.largeSpacing
                    spacing: Kirigami.Units.smallSpacing * 2
                    Kirigami.Icon {
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: implicitWidth
                        source: deviceItem.deviceOperationResult === 0 ? "dialog-ok" : "dialog-error"
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: deviceItem.deviceMessage
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}
