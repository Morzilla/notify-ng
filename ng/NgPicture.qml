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
    readonly property bool shows: direct ? plain.status === Image.Ready && natural.width > 0 : maker.hasPreview

    // how large it is on this screen (of a preview: only its proportions). (0, 0): not known yet
    readonly property size natural: {
        if (!direct) {
            return maker.hasPreview ? Qt.size(image.nativeWidth, image.nativeHeight) : Qt.size(0, 0);
        }
        NgClips.measures;
        const size = String(url) ? NgClips.sizeOf(url) : Qt.size(0, 0);
        return size.width > 0 ? Qt.size(size.width / NgLook.ratio, size.height / NgLook.ratio) : Qt.size(0, 0);
    }
    // It fills its place. One of quite other proportions, or that would be blown up, is there as it is: only a blurred piece of it would be seen
    readonly property size whole: {
        const w = natural.width, h = natural.height, across = width - 2 * inset, down = height - 2 * inset;
        if (w <= 0 || h <= 0 || across <= 0 || down <= 0) {
            return Qt.size(0, 0);
        }
        const other = w / h / (across / down);
        if (other < 3 && other > 1 / 3 && (!direct || Math.max(across / w, down / h) < 1.5)) {
            return Qt.size(0, 0);
        }
        const part = Math.min(across / w, down / h, direct ? 1 : Infinity);
        return Qt.size(Math.max(2, Math.round(w * part)), Math.max(2, Math.round(h * part)));
    }

    Rectangle {
        anchors.fill: parent
        radius: NgLook.px(11)
        color: NgLook.control
    }
    Thumbnailer {
        id: maker
        // (asked of the address itself: one of the clipboard's must not get here, not even for a moment)
        url: picture.direct || String(picture.url).includes("/klipper/data/") ? "" : picture.url
        size: Qt.size(192 * Screen.devicePixelRatio, 192 * Screen.devicePixelRatio)
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 0.62
        height: width
        visible: picture.direct ? plain.status !== Image.Ready && again.times > 0 : !maker.hasPreview
        source: picture.direct ? "image-x-generic-symbolic" : maker.iconName || "document-symbolic"
        roundToIconSize: false
    }
    // (between two steps of the screen it would come out over the rim)
    readonly property real inset: NgLook.ratio % 1 === 0 ? 0 : 1 / NgLook.ratio
    Item {
        id: frame
        anchors.centerIn: parent
        width: picture.whole.width > 0 ? picture.whole.width : parent.width - 2 * picture.inset
        height: picture.whole.height > 0 ? picture.whole.height : parent.height - 2 * picture.inset
    }
    KQuickControlsAddons.QImageItem {
        id: image
        anchors.fill: frame
        visible: false
        layer.enabled: !picture.direct
        image: maker.image
        fillMode: KQuickControlsAddons.QImageItem.PreserveAspectCrop
        smooth: true
    }
    Image {
        id: plain
        anchors.fill: frame
        visible: false
        layer.enabled: picture.direct
        source: picture.direct && !again.running ? picture.url : ""
        asynchronous: true
        onSourceChanged: {
            if (picture.direct && picture.url !== again.of) {
                again.of = picture.url;
                again.times = 0;
            }
        }
        onStatusChanged: {
            if (status === Image.Error && again.times < 6 && NgClips.sizeOf(picture.url).width >= 0) {
                ++again.times;
                again.start();
            }
        }
        // (in steps: while something grows it is not read again and again)
        sourceSize: Qt.size(64 * Math.ceil(width * NgLook.ratio / 64), 64 * Math.ceil(height * NgLook.ratio / 64))
        fillMode: Image.PreserveAspectCrop
        retainWhileLoading: true
    }
    // (it may still be on its way to the disk)
    Timer {
        id: again
        property url of
        property int times: 0
        interval: 700
    }
    Rectangle {
        id: shape
        anchors.fill: frame
        radius: picture.whole.width > 0 ? Math.min(NgLook.px(5), width / 5, height / 5) : NgLook.px(11)
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        anchors.fill: frame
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
