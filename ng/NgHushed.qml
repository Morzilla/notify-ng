/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// A program without popups for a while: it stays written over the list, so that nobody wonders where they are.

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: hushed

    required property var silence
    signal ended

    implicitHeight: NgLook.px(46)
    radius: NgLook.px(14)
    border.width: 1
    border.color: NgLook.rim
    gradient: Gradient {
        GradientStop {
            position: 0
            color: NgLook.trayTop
        }
        GradientStop {
            position: 1
            color: NgLook.trayFoot
        }
    }
    RowLayout {
        anchors {
            fill: parent
            leftMargin: NgLook.px(15)
            rightMargin: NgLook.px(8)
        }
        spacing: NgLook.px(9)
        Kirigami.Icon {
            implicitWidth: NgLook.px(17)
            implicitHeight: NgLook.px(17)
            source: NgHistory.sign("sign-mute")
            isMask: true
            color: NgLook.soft
            roundToIconSize: false
        }
        NgLabel {
            Layout.fillWidth: true
            Layout.maximumWidth: Math.ceil(implicitWidth)
            text: NgHistory.t("%1 is silent", "%1 in silenzio").arg(hushed.silence.name)
            font.weight: Font.DemiBold
        }
        NgLabel {
            Layout.fillWidth: true
            Layout.minimumWidth: Math.ceil(implicitWidth)
            small: true
            text: NgHistory.t("until %1", "fino alle %1").arg(NgHistory.clock(hushed.silence.until))
        }
        NgButton {
            implicitHeight: NgLook.px(28)
            text: NgHistory.t("End", "Riattiva")
            hint: NgHistory.t("Its popups come again", "I suoi avvisi compaiono di nuovo")
            Accessible.name: NgHistory.t("End the silence of %1", "Riattiva %1").arg(hushed.silence.name)
            onClicked: hushed.ended()
        }
    }
}
