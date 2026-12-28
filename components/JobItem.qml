/*
    SPDX-FileCopyrightText: 2019 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2024 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQml
import QtCore

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons

import org.kde.notificationmanager as NotificationManager

import plasma.applet.org.morzilla.ngnotify as Notifications

// NG: a job as Breeze NG draws it. Where from and where to, with pause and cancel; the file going now, how far the job
// has come; under them the speed in a band that is the progress too (SpeedChart). Done, the buttons to open the result.
ColumnLayout {
    id: jobItem

    property ModelInterface modelInterface

    readonly property int totalFiles: modelInterface.jobDetails && modelInterface.jobDetails.totalFiles || 0
    readonly property bool running: modelInterface.jobState !== NotificationManager.Notifications.JobStateStopped
    readonly property bool paused: modelInterface.jobState === NotificationManager.Notifications.JobStateSuspended

    readonly property alias menuOpen: otherFileActionsMenu.visible
    // (in a popup the job is drawn large, its percentage beside its name above; in the history as before)
    readonly property bool big: !modelInterface.inHistory

    // the file going now, and the place it comes from (the first one seen: the source of the whole job)
    readonly property string current: modelInterface.jobDetails ? (modelInterface.jobDetails.descriptionValue1 || "") : ""
    property string firstSource: ""
    onCurrentChanged: if (firstSource === "" && current !== "") firstSource = current

    spacing: Kirigami.Units.smallSpacing * 2

    // the last part of a path or address, readable
    function lastPart(text: string): string {
        let t = text.replace(/\/+$/, "");
        t = t.substring(t.lastIndexOf("/") + 1);
        try {
            return decodeURIComponent(t);
        } catch (e) {
            return t;
        }
    }
    // a place as people call it: the device of a phone, the host of a server, the folder of a local file
    function placeOf(text: string, isFolder: bool): string {
        if (text === "") {
            return "";
        }
        const desktop = StandardPaths.writableLocation(StandardPaths.DesktopLocation).toString();
        if (text.startsWith("desktop:")) {
            return lastPart(desktop);
        }
        const scheme = text.indexOf(":/") > 0 ? text.substring(0, text.indexOf(":/")) : "file";
        if (scheme === "file" || text.startsWith("/")) {
            const path = text.replace(/^file:\/\//, "");
            return lastPart(isFolder ? path : path.substring(0, path.lastIndexOf("/")));
        }
        const rest = text.substring(text.indexOf(":/") + 2).replace(/^\/+/, "");
        const first = rest.split("/")[0];
        const host = first.indexOf("@") >= 0 ? first.substring(first.indexOf("@") + 1) : first;
        try {
            return decodeURIComponent(host);
        } catch (e) {
            return host;
        }
    }
    function iconFor(name: string): string {
        const ext = name.substring(name.lastIndexOf(".") + 1).toLowerCase();
        if (["jpg", "jpeg", "png", "gif", "webp", "heic", "avif", "bmp", "tif", "tiff", "dng", "svg"].includes(ext)) return "image-x-generic";
        if (["mp4", "mkv", "mov", "avi", "webm", "3gp"].includes(ext)) return "video-x-generic";
        if (["mp3", "flac", "ogg", "opus", "m4a", "wav", "aac"].includes(ext)) return "audio-x-generic";
        if (ext === "pdf") return "application-pdf";
        if (["zip", "gz", "xz", "7z", "rar", "tar", "zst", "bz2"].includes(ext)) return "package-x-generic";
        if (["txt", "md", "log"].includes(ext)) return "text-x-generic";
        return name.indexOf(".") > 0 ? "text-x-generic" : "folder";
    }

    readonly property string fromPlace: placeOf(firstSource, false)
    // (where the job goes; without it, the folder of the file being written)
    readonly property string destination: modelInterface.jobDetails ? (modelInterface.jobDetails.effectiveDestUrl?.toString() ?? "") : ""
    readonly property string writing: modelInterface.jobDetails ? (modelInterface.jobDetails.descriptionValue2 || "") : ""
    readonly property string toPlace: destination !== "" ? placeOf(destination, jobItem.totalFiles !== 1)
        : (writing !== "" ? placeOf(writing.substring(0, writing.lastIndexOf("/")), true) : "")
    // the accent as the Plasma style fills its switches and bars with: the colour of a button under the pointer (the
    // selection's colour is a deep one on dark schemes, made to stand behind text, and on the dark popup it was another
    // blue than the rest of Plasma's)
    readonly property color accent: Kirigami.Theme.hoverColor

    Notifications.FileInfo {
        id: fileInfo
        url: jobItem.totalFiles === 1 ? (jobItem.modelInterface.jobDetails?.effectiveDestUrl ?? "") : ""
    }

    // where from, where to; pause and cancel
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: jobItem.running

        Repeater {
            model: [jobItem.fromPlace, jobItem.toPlace]
            delegate: RowLayout {
                id: placeDelegate
                required property string modelData
                required property int index
                spacing: Kirigami.Units.smallSpacing
                visible: modelData !== ""
                Kirigami.Icon {
                    visible: placeDelegate.index === 1 && jobItem.fromPlace !== ""
                    source: "go-next-symbolic"
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                }
                Rectangle {
                    Layout.maximumWidth: jobItem.width * 0.36
                    implicitWidth: placeLabel.implicitWidth + Kirigami.Units.largeSpacing * 2
                    implicitHeight: placeLabel.implicitHeight + Kirigami.Units.smallSpacing
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
                    PlasmaComponents3.Label {
                        id: placeLabel
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - Kirigami.Units.largeSpacing * 2)
                        text: placeDelegate.modelData
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        font.weight: Font.DemiBold
                        elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        PlasmaComponents3.ToolButton {
            id: suspendButton
            flat: !jobItem.big
            visible: jobItem.modelInterface.suspendable
            icon.name: jobItem.paused ? "media-playback-start-symbolic" : "media-playback-pause-symbolic"
            display: QQC2.AbstractButton.IconOnly
            text: jobItem.paused ? i18ndc("plasma_applet_org.kde.plasma.notifications", "Resume paused job", "Resume")
                                 : i18ndc("plasma_applet_org.kde.plasma.notifications", "Pause running job", "Pause")
            onClicked: jobItem.paused ? jobItem.modelInterface.resumeJobClicked() : jobItem.modelInterface.suspendJobClicked()
            PlasmaComponents3.ToolTip { text: suspendButton.text }
        }
        PlasmaComponents3.ToolButton {
            id: killButton
            flat: !jobItem.big
            visible: jobItem.modelInterface.killable
            icon.name: "dialog-cancel-symbolic"
            display: QQC2.AbstractButton.IconOnly
            text: i18ndc("plasma_applet_org.kde.plasma.notifications", "Cancel running job", "Cancel")
            onClicked: jobItem.modelInterface.killJobClicked()
            PlasmaComponents3.ToolTip { text: killButton.text }
        }
    }

    // the file going now, how far the job has come
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing
        visible: jobItem.running

        Kirigami.Icon {
            visible: jobItem.current !== ""
            source: jobItem.iconFor(jobItem.lastPart(jobItem.current))
            implicitWidth: jobItem.big ? Kirigami.Units.iconSizes.large : Kirigami.Units.iconSizes.medium
            implicitHeight: implicitWidth
            // (a file icon is drawn with some room around it: moved left by that room, its picture lines up with the text)
            Layout.leftMargin: -Math.round(implicitWidth / 10)
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: jobItem.lastPart(jobItem.current)
                font.weight: Font.DemiBold
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * (jobItem.big ? 1.12 : 1)
                elide: Text.ElideMiddle
                textFormat: Text.PlainText
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                opacity: 0.85
                font: Kirigami.Theme.smallFont
                textFormat: Text.PlainText
                elide: Text.ElideRight
                visible: text !== ""
                text: {
                    const details = jobItem.modelInterface.jobDetails;
                    if (!details) {
                        return "";
                    }
                    const bytes = details.totalBytes > 0 && details.processedBytes > 0
                        ? i18ndc("plasma_applet_org.kde.plasma.notifications", "How many bytes have been copied", "%2 of %1",
                                 KCoreAddons.Format.formatByteSize(details.totalBytes), KCoreAddons.Format.formatByteSize(details.processedBytes))
                        : "";
                    if (details.totalFiles > 1) {
                        const files = i18ndcp("plasma_applet_org.kde.plasma.notifications", "How many files have been copied", "%3 of %2 file", "%3 of %2 files",
                                              details.totalFiles, details.totalFiles.toLocaleString(Qt.locale(), 'f', 0),
                                              details.processedFiles.toLocaleString(Qt.locale(), 'f', 0));
                        // (large, the bytes too: the files alone say little when some are films and some photos)
                        return jobItem.big && bytes !== "" ? files + " · " + bytes : files;
                    }
                    return bytes;
                }
            }
        }
        PlasmaComponents3.Label {
            visible: !jobItem.big && jobItem.modelInterface.percentage > 0
            text: i18ndc("plasma_applet_org.kde.plasma.notifications", "Percentage of a job", "%1%", jobItem.modelInterface.percentage || "0")
            font.weight: Font.Bold
            // (the text's own colour: the accent on the accent-tinted popup was hardly read, 2026-12-20)
            color: Kirigami.Theme.textColor
            textFormat: Text.PlainText
        }
    }

    SpeedChart {
        id: speedChart
        accent: jobItem.accent
        big: jobItem.big
        Layout.fillWidth: true
        Layout.preferredWidth: Notifications.Globals.popupWidth
        // (lined up with the text above; a little off the popup's bottom)
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        modelInterface: jobItem.modelInterface
        visible: jobItem.running
        enabled: !jobItem.paused
    }

    Row {
        id: fileActionsRow
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        // We want the actions to be right-aligned but Row also reverses
        // the order of items, so we put them in reverse order
        layoutDirection: Qt.RightToLeft
        visible: (jobItem.modelInterface.jobDetails?.effectiveDestUrl?.toString() ?? "") !== "" && !fileInfo.error

        PlasmaComponents3.Button {
            id: otherFileActionsButton
            Kirigami.Theme.textColor: Notifications.NgLook.ink
            height: Math.max(implicitHeight, openButton.implicitHeight)
            icon.name: "application-menu-symbolic"
            checkable: true
            text: openButton.visible ? "" : Accessible.name
            Accessible.name: i18nd("plasma_applet_org.kde.plasma.notifications", "More Options…")
            onPressedChanged: {
                if (pressed) {
                    checked = Qt.binding(function() {
                        return otherFileActionsMenu.visible;
                    });
                    otherFileActionsMenu.visualParent = this;
                    // -1 tells it to "align bottom left of visualParent (this)"
                    otherFileActionsMenu.open(-1, -1);
                }
            }

            PlasmaComponents3.ToolTip {
                text: parent.Accessible.name
                enabled: otherFileActionsButton.text === ""
            }

            Notifications.FileMenu {
                id: otherFileActionsMenu
                url: jobItem.modelInterface.jobDetails?.effectiveDestUrl ?? ""
                onActionTriggered: action => jobItem.modelInterface.fileActionInvoked(action)
            }
        }

        PlasmaComponents3.Button {
            id: openButton
            Kirigami.Theme.textColor: Notifications.NgLook.ink
            width: Math.min(implicitWidth, jobItem.width - otherFileActionsButton.width - fileActionsRow.spacing)
            height: Math.max(implicitHeight, otherFileActionsButton.implicitHeight)
            text: i18nd("plasma_applet_org.kde.plasma.notifications", "Open")
            onClicked: jobItem.modelInterface.openUrl(jobItem.modelInterface.jobDetails.effectiveDestUrl)

            states: [
                State {
                    when: jobItem.modelInterface.jobDetails && jobItem.modelInterface.jobDetails.totalFiles !== 1
                    PropertyChanges {
                        openButton.text: i18nd("plasma_applet_org.kde.plasma.notifications", "Open Containing Folder")
                        openButton.icon.name: "folder-open-symbolic"
                    }
                },
                State {
                    when: fileInfo.openAction !== null
                    PropertyChanges {
                        openButton.text: fileInfo.openAction.text
                        openButton.icon.name: fileInfo.openActionIconName
                        openButton.visible: fileInfo.openAction.enabled
                        openButton.onClicked: {
                            fileInfo.openAction.trigger();
                            jobItem.modelInterface.fileActionInvoked(fileInfo.openAction);
                        }
                    }
                }
            ]
        }
    }
}
