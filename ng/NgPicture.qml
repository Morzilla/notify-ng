/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What a file looks like, from the same maker of previews as the file manager's.

import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons
import plasma.applet.org.morzilla.ngnotify

Item {
    id: picture

    property url url
    // Read from the picture itself, in a thread and no larger than it is shown: one of the clipboard must not leave a preview on the disk
    property bool direct: false
    // a recording
    property bool video: false
    readonly property bool shows: direct ? plain.status === Image.Ready : maker.hasPreview

    Rectangle {
        anchors.fill: parent
        radius: NgLook.px(11)
        color: NgLook.control
    }
    Thumbnailer {
        id: maker
        url: picture.direct ? "" : picture.url
        size: Qt.size(192 * Screen.devicePixelRatio, 192 * Screen.devicePixelRatio)
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 0.62
        height: width
        visible: picture.direct ? plain.status === Image.Error : !maker.hasPreview
        source: picture.direct ? "image-x-generic-symbolic" : maker.iconName || "document-symbolic"
        roundToIconSize: false
    }
    // (between two steps of the screen it would come out over the rim)
    readonly property real inset: NgLook.ratio % 1 === 0 ? 0 : 1 / NgLook.ratio
    KQuickControlsAddons.QImageItem {
        id: image
        anchors.fill: parent
        anchors.margins: picture.inset
        visible: false
        layer.enabled: !picture.direct
        image: maker.image
        fillMode: KQuickControlsAddons.QImageItem.PreserveAspectCrop
        smooth: true
    }
    Image {
        id: plain
        anchors.fill: parent
        anchors.margins: picture.inset
        visible: false
        layer.enabled: picture.direct
        source: picture.direct ? picture.url : ""
        asynchronous: true
        // (in steps: while something grows it is not read again and again)
        sourceSize: Qt.size(64 * Math.ceil(width * NgLook.ratio / 64), 64 * Math.ceil(height * NgLook.ratio / 64))
        fillMode: Image.PreserveAspectCrop
        retainWhileLoading: true
    }
    Rectangle {
        id: shape
        anchors.fill: parent
        anchors.margins: picture.inset
        radius: NgLook.px(11)
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        anchors.fill: parent
        anchors.margins: picture.inset
        visible: picture.shows
        source: picture.direct ? plain : image
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(NgLook.px(44), 0.6 * Math.min(parent.width, parent.height))
        height: width
        radius: width / 2
        visible: picture.video && picture.shows
        color: Qt.rgba(0.04, 0.06, 0.12, 0.62)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.5)
        Kirigami.Icon {
            anchors.centerIn: parent
            width: parent.width * 0.5
            height: width
            source: "media-playback-start-symbolic"
            isMask: true
            color: "white"
            roundToIconSize: false
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: NgLook.px(11)
        color: "transparent"
        border.width: 1
        border.color: NgLook.rim
    }
}
