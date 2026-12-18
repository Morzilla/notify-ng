/*
    SPDX-FileCopyrightText: 2016 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

import org.kde.breeze.components
import "timer.js" as AutoTriggerTimer

// NG: a large tile, a rounded square of glass with the icon and the name under it. The one with the focus (the
// action the screen would take, or the one chosen with the keys) in the accent.
ActionButton {
    id: tile
    // otherwise the Button color group is used
    // and text legibility is broken with light themes
    // which set their own color scheme
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary

    Layout.alignment: Qt.AlignTop

    // (the accent the Plasma style uses: the scheme's hover colour of its buttons, read outside the Complementary set)
    readonly property color accent: accentSource.Kirigami.Theme.hoverColor
    readonly property bool lit: tile.activeFocus

    Item {
        id: accentSource
        // (shown, of no size: a hidden item's theme gave black)
        width: 0
        height: 0
        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Button
    }

    icon.width: Kirigami.Units.iconSizes.medium
    icon.height: Kirigami.Units.iconSizes.medium

    leftInset: 0
    rightInset: 0
    padding: 0
    opacity: 1
    font.underline: false // See https://phabricator.kde.org/D9452

    background: Rectangle {
        implicitWidth: Kirigami.Units.gridUnit * 5.5
        implicitHeight: Kirigami.Units.gridUnit * 6.5
        radius: Kirigami.Units.gridUnit
        color: tile.lit ? tile.accent : Qt.rgba(1, 1, 1, tile.down ? 0.24 : tile.hovered ? 0.18 : 0.10)
        Behavior on color {
            ColorAnimation { duration: Kirigami.Units.shortDuration }
        }
    }

    contentItem: Item {
        implicitWidth: Kirigami.Units.gridUnit * 5.5
        implicitHeight: Kirigami.Units.gridUnit * 6.5
        Column {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.largeSpacing * 2
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                source: tile.icon.name
                implicitWidth: tile.icon.width
                implicitHeight: tile.icon.height
                color: tile.lit ? "#10213a" : "white"
                isMask: true
            }
            PlasmaComponents3.Label {
                width: parent.width
                text: tile.Kirigami.MnemonicData.richTextLabel
                horizontalAlignment: Text.AlignHCenter
                textFormat: Text.StyledText
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: tile.lit ? "#10213a" : "white"
                font.weight: tile.lit ? Font.Bold : Font.Normal
            }
        }
    }

    Keys.onPressed: (event) => {
        AutoTriggerTimer.cancelAutoTrigger();
        event.accepted = false;
    }
}
