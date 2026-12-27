/*
    SPDX-FileCopyrightText: 2014 Martin Klapetek <mklapetek@kde.org>
    SPDX-FileCopyrightText: 2019 Kai Uwe Broulik <kde@broulik.de>
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtCore
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

// NG: the on-screen display (volume, brightness, keyboard light...) as one low bar: the icon, a thin band of the
// accent that fills as far as the value, the value in the accent. What the value is of (the device, the screen)
// small above the band. A message with no value (a mode turned on or off) stays a heading.
RowLayout {
    id: root

    // OSD Timeout in msecs - how long it will stay on the screen
    property int timeout: 1800
    // This is either a text or a number, if showingProgress is set to true,
    // the number will be used as a value for the progress bar
    property var osdValue
    // Maximum percent value
    property int osdMaxValue: 100
    // Additional text if showingProgress is set to true
    property string osdAdditionalText: ""
    // Icon name to display
    property string icon
    // Set to true if the value is meant for progress bar,
    // false for displaying the value as normal text
    property bool showingProgress: false

    // the accent the Plasma style fills its bars with (the scheme's hover colour, as the notifications NG)
    readonly property color accent: Kirigami.Theme.hoverColor
    readonly property real value: Number(root.osdValue) || 0
    // The other end of the band: the second colour of Breeze NG's settings, or, if none was chosen or it is too close to
    // the accent, the next hue (Helper::auroraSecondHue). They are read whenever it comes up: this file has no engine of its own
    property color chosenSecond: "transparent"
    readonly property color second: {
        const own = chosenSecond.a > 0 && chosenSecond.hslHue >= 0, apart = Math.abs(chosenSecond.hslHue - accent.hslHue);
        const hue = own && Math.min(apart, 1 - apart) > 0.05 ? chosenSecond.hslHue : (Math.max(0, accent.hslHue) + 0.17) % 1;
        return Qt.hsla(hue, accent.hslSaturation, accent.hslLightness, 1);
    }
    Settings {
        id: breeze
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/breezengrc"
        category: "Common"
    }
    function readSecond() {
        breeze.sync();
        const name = String(breeze.value("AuroraSecondAccent", ""));
        chosenSecond = /^#[0-9a-f]{6}$/i.test(name) ? name : "transparent";
    }
    Component.onCompleted: readSecond()
    Window.onVisibilityChanged: if (Window.visibility !== Window.Hidden) {
        readSecond();
    }

    function formatPercent(number) {
        return i18nc("Percentage value", "%1%", number);
    }

    spacing: Kirigami.Units.largeSpacing

    // (2026-12-20, "anche le notifiche OSD falle più belline": the icon on a round badge in the gradient of the two
    // colours, a thicker band with a soft light under what is filled, the value in the text's colour, which the accent
    // on the accent-tinted bar was not)
    Rectangle {
        id: badge
        Layout.leftMargin: Kirigami.Units.smallSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        Layout.alignment: Qt.AlignVCenter
        visible: iconItem.valid
        implicitWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.smallSpacing * 2
        implicitHeight: implicitWidth
        radius: width / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: root.accent }
            GradientStop { position: 1; color: root.second }
        }
        Kirigami.Icon {
            id: iconItem
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.smallMedium
            height: width
            source: root.icon + (Application.layoutDirection === Qt.RightToLeft ? "-rtl" : "")
            color: "white"
            isMask: true
        }
    }

    // a message alone (no value): as before, a heading
    PlasmaExtras.Heading {
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        Layout.leftMargin: badge.visible ? 0 : Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        level: 4
        horizontalAlignment: badge.visible ? Text.AlignLeft : Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
        text: root.showingProgress ? "" : (root.osdValue ?? "")
        visible: !root.showingProgress && text !== ""
    }

    ColumnLayout {
        visible: root.showingProgress
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        // what the value is of: the device, the screen
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.osdAdditionalText
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        // the band: the whole of it faint, the value in the accent (over 100 %, the part past it in the warning colours)
        Item {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: 8
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Qt.alpha(Kirigami.Theme.textColor, 0.14)
            }
            // a soft light under the filled part
            Rectangle {
                x: -2
                y: -2
                height: parent.height + 4
                radius: height / 2
                width: fill.width + 4
                visible: fill.width > 0 && root.value <= 100
                opacity: 0.35
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: root.accent }
                    GradientStop { position: 1; color: root.second }
                }
                layer.enabled: true
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blur: 0.6
                    blurMax: 16
                }
            }
            Rectangle {
                id: fill
                height: parent.height
                radius: height / 2
                width: Math.round(parent.width * Math.min(1, Math.max(0, root.value / Math.max(1, root.osdMaxValue))))
                color: root.value > 125 ? Kirigami.Theme.negativeTextColor : root.value > 100 ? Kirigami.Theme.neutralTextColor : root.accent
                // (up to 100 %: a gradient from the accent to the second colour, as Breeze NG's sliders; it spans the whole
                // band, half way half of it shows)
                gradient: root.value > 100 ? null : bandGradient
                Gradient {
                    id: bandGradient
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: root.accent }
                    GradientStop {
                        position: Math.max(0.01, root.osdMaxValue / Math.max(1, root.value))
                        color: root.second
                    }
                }
                Behavior on width {
                    NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    // Get the width of a three-digit number so we can size the label
    // to the maximum width to avoid the band resizing itself
    TextMetrics {
        id: widestLabelSize
        text: root.formatPercent(root.osdMaxValue)
        font: percentageLabel.font
    }

    PlasmaComponents3.Label {
        id: percentageLabel
        visible: root.showingProgress
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.preferredWidth: Math.ceil(widestLabelSize.advanceWidth)
        Layout.alignment: Qt.AlignVCenter
        horizontalAlignment: Text.AlignRight
        text: root.formatPercent(Math.round(root.value))
        textFormat: Text.PlainText
        wrapMode: Text.NoWrap
        font.weight: Font.Bold
        font.features: Object.assign({}, Kirigami.Theme.defaultFont.features, { "tnum": 1 })
        // (a subtle sign that the volume might be dangerously high, as plasma-pa's ListItemBase and VolumeSlider)
        color: root.value > 125 ? Kirigami.Theme.negativeTextColor : root.value > 100 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
    }
}
