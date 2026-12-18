/*
    SPDX-FileCopyrightText: 2025 Méven Car <meven@kde.org>
    SPDX-FileCopyrightText: 2025 Arjen Hiemstra <ahiemstra@heimr.nl>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQml
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects

import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.components as PlasmaComponents3


// NG: the speed of the job drawn in a band that is its progress too: the curve runs from the left as far as the job
// has come, the rest of the band is what is left. The speed of now is a dashed line across, and written in a corner.
// Without a size to go by (the job tells no bytes) a plain progress bar, as before.
Item {
    id: root

    property ModelInterface modelInterface
    property bool expanded // (no longer used: the band is always there)

    property real speed
    property real previousSpeed: -1
    property int previousProcessed: 0
    property real maxSpeed: 0

    readonly property real resolution: (modelInterface.jobDetails?.totalBytes ?? 0) / 100
    // (the scheme's highlight is a deep colour on dark schemes, made for a selection's background: too dark for a line)
    readonly property color accent: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
        ? Qt.lighter(Kirigami.Theme.highlightColor, 1.7) : Kirigami.Theme.highlightColor
    readonly property bool hasChart: resolution > 0 && values.length >= 2 && revision >= 0

    // the speeds so far, one for each hundredth of the job's bytes, and a revision that tells the drawing to follow
    property var values: []
    property int revision: 0

    function appendSpeed(processedBytes, speed) {
        if (root.resolution <= 0) {
            return;
        }
        const processed = Math.min(100, Math.round(processedBytes / root.resolution));
        const processedChange = processed - root.previousProcessed;
        if (processedChange <= 0) {
            return;
        }
        // (the speed the job tells jumps at every file: the curve follows a running mean of it)
        speed = root.previousSpeed < 0 ? speed : root.previousSpeed * 0.55 + speed * 0.45;
        // (shown in the middle of a job: what came before is not known, it is drawn at the speed of now)
        const from = root.previousSpeed < 0 ? speed : root.previousSpeed;
        // (a new list each time: a list kept in a property is handed out as a copy, and what is pushed onto one is lost)
        const values = root.values.slice();
        if (values.length === 0) {
            values.push(from);
        }
        for (let i = 1; i <= processedChange; ++i) {
            const value = from + (speed - from) * i / processedChange;
            values.push(value);
            root.maxSpeed = Math.max(root.maxSpeed, value);
        }
        root.values = values;
        root.previousProcessed = processed;
        root.previousSpeed = speed;
        root.revision++;
    }

    // the curve through the speeds, smooth (Catmull-Rom, a few steps between two speeds), in a box of w x h
    function curve(w, h, revision) {
        const v = root.values;
        const top = Math.max(1, root.maxSpeed * 1.7); // (room above the curve for the speed written in the corner)
        const at = i => Qt.point(i / 100 * w, h - Math.max(0, v[Math.max(0, Math.min(v.length - 1, i))]) / top * h);
        const out = [];
        for (let i = 0; i + 1 < v.length; ++i) {
            const p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2);
            for (let k = 0; k < 4; ++k) {
                const t = k / 4, t2 = t * t, t3 = t2 * t;
                out.push(Qt.point(p1.x + (p2.x - p0.x) / 2 * t + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) / 2 * t2 + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) / 2 * t3,
                                  Math.min(h, p1.y + (p2.y - p0.y) / 2 * t + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) / 2 * t2 + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) / 2 * t3)));
            }
        }
        if (v.length > 0) {
            out.push(at(v.length - 1));
        }
        return out;
    }

    Layout.fillWidth: true
    implicitHeight: hasChart ? Kirigami.Units.gridUnit * 3.5 : progressRow.implicitHeight
    Layout.minimumHeight: implicitHeight

    // the band's shape, for cutting what is drawn in it
    Item {
        id: bandShape
        anchors.fill: band
        visible: false
        layer.enabled: true
        layer.smooth: true
        Rectangle {
            anchors.fill: parent
            radius: band.radius
            color: "black"
        }
    }

    Rectangle {
        id: band
        anchors.fill: parent
        visible: root.hasChart
        radius: Kirigami.Units.cornerRadius
        color: Qt.alpha(Kirigami.Theme.textColor, 0.06)
        opacity: root.enabled ? 1 : 0.5
        // (clip cuts square corners: what is drawn inside is cut to the band's round shape instead)
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: bandShape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Item {
            id: chart
            anchors.fill: parent
            anchors.topMargin: Kirigami.Units.smallSpacing
            readonly property real scaleTop: Math.max(1, root.maxSpeed * 1.7)
            readonly property var line: root.curve(width, height, root.revision)

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: Qt.alpha(root.accent, 0.34)
                    PathPolyline {
                        path: chart.line.length > 1 ? [Qt.point(chart.line[0].x, chart.height)].concat(chart.line, [Qt.point(chart.line[chart.line.length - 1].x, chart.height)]) : []
                    }
                }
                ShapePath {
                    strokeColor: root.accent
                    strokeWidth: 2
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.RoundCap
                    PathPolyline {
                        path: chart.line
                    }
                }
            }
            Accessible.role: Accessible.Chart
            Accessible.name: i18nd("plasma_applet_org.kde.plasma.notifications", "Speed")
        }

        // the speed of now, across the band
        Shape {
            id: speedLine
            anchors.fill: chart
            visible: root.speed > 0
            readonly property real lineY: chart.height * (1 - Math.min(root.speed, chart.scaleTop) / chart.scaleTop)
            ShapePath {
                strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.45)
                strokeWidth: 1
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 3]
                fillColor: "transparent"
                startX: 0
                startY: speedLine.lineY
                PathLine { x: chart.width; y: speedLine.lineY }
            }
        }

        // where the job is
        Rectangle {
            x: Math.round(chart.width * Math.max(0, root.values.length - 1) / 100)
            width: 1
            height: parent.height
            color: root.accent
            opacity: 0.8
        }

        PlasmaComponents3.Label {
            anchors {
                top: parent.top
                right: parent.right
                topMargin: Math.round(Kirigami.Units.smallSpacing / 2)
                rightMargin: Kirigami.Units.smallSpacing * 2
            }
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: Font.DemiBold
            textFormat: Text.PlainText
            visible: root.speed > 0
            text: i18nd("plasma_applet_org.kde.plasma.notifications", "Speed") + ": "
                + i18ndc("plasma_applet_org.kde.plasma.notifications", "Bytes per second", "%1/s", KCoreAddons.Format.formatByteSize(root.speed))
        }
    }

    Component.onCompleted: () => {
        if (modelInterface.jobDetails && modelInterface.jobDetails.processedBytes > 0) {
            root.appendSpeed(modelInterface.jobDetails.processedBytes, modelInterface.jobDetails.speed);
            root.speed = modelInterface.jobDetails.speed;
        }
    }

    Connections {
        target: root.modelInterface.jobDetails

        function onProcessedBytesChanged() {
            root.appendSpeed(root.modelInterface.jobDetails.processedBytes, root.modelInterface.jobDetails.speed);
            root.speed = root.modelInterface.jobDetails.speed;
        }
        function onSpeedChanged() {
            root.speed = root.modelInterface.jobDetails.speed;
        }
    }

    RowLayout {
        id: progressRow
        visible: !root.hasChart
        anchors.fill: root
        spacing: Kirigami.Units.largeSpacing

        PlasmaComponents3.ProgressBar {
            id: progressBar
            Layout.fillWidth: true
            from: 0
            to: 100
            value: root.modelInterface.percentage
            indeterminate: visible && Window.window && Window.window.visible && root.modelInterface.percentage < 1
                           && root.modelInterface.jobState === NotificationManager.Notifications.JobStateRunning
                           && (root.modelInterface.jobDetails.processedBytes === 0 || root.modelInterface.jobDetails.totalBytes === 0)
                           && root.modelInterface.jobDetails.processedFiles === 0
        }
    }
}
