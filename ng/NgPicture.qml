/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What a file looks like, from the same maker of previews as the file manager's.

import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrolsaddons as KQuickControlsAddons
import plasma.applet.org.kde.plasma.notifications

Item {
    id: picture

    property url url

    Rectangle {
        anchors.fill: parent
        radius: NgLook.px(11)
        color: NgLook.control
    }
    Thumbnailer {
        id: maker
        url: picture.url
        size: Qt.size(192 * Screen.devicePixelRatio, 192 * Screen.devicePixelRatio)
    }
    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 0.62
        height: width
        visible: !maker.hasPreview
        source: maker.iconName || "document-symbolic"
        roundToIconSize: false
    }
    KQuickControlsAddons.QImageItem {
        id: image
        anchors.fill: parent
        visible: false
        layer.enabled: true
        image: maker.image
        fillMode: KQuickControlsAddons.QImageItem.PreserveAspectCrop
        smooth: true
    }
    Rectangle {
        id: shape
        anchors.fill: parent
        radius: NgLook.px(11)
        visible: false
        layer.enabled: true
    }
    MultiEffect {
        anchors.fill: parent
        visible: maker.hasPreview
        source: image
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
    Rectangle {
        anchors.fill: parent
        radius: NgLook.px(11)
        color: "transparent"
        border.width: 1
        border.color: NgLook.rim
    }
}
