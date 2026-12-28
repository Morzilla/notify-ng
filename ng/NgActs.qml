/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What can be done with an entry the pointer or the keyboard is at: remind him later, everything else, take it away.

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import plasma.applet.org.morzilla.ngnotify

Row {
    id: acts

    // (its `entry` and its `page`)
    required property Item owner
    readonly property var entry: owner.entry
    readonly property Item page: owner.page

    height: NgLook.px(28)

    component Act: T.AbstractButton {
        id: act
        property string sign
        property bool held: false
        width: NgLook.px(28)
        height: width
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Accessible.name: text
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        PC3.ToolTip.text: text
        PC3.ToolTip.visible: hovered && !down && !acts.page.menuOpen
        PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
        background: NgSelection {
            readonly property bool on: act.held || act.down
            radius: height / 2
            from: on ? NgLook.chosen : act.hovered ? NgLook.hover : "transparent"
            to: on ? NgLook.chosenEnd : act.hovered ? NgLook.hover : "transparent"
            border.width: act.visualFocus ? Math.max(1, NgLook.px(1.5)) : 0
            border.color: NgLook.chosenEdge
        }
        contentItem: Item {
            Kirigami.Icon {
                anchors.centerIn: parent
                width: NgLook.px(16)
                height: width
                source: NgHistory.sign("sign-" + act.sign)
                isMask: true
                color: act.held || act.down ? NgLook.chosenInk : NgLook.ink
                roundToIconSize: false
            }
        }
    }
    Act {
        visible: acts.page.canKeep(acts.entry)
        sign: "later"
        held: acts.page.menuFrom === this
        text: NgHistory.t("Remind me", "Ricordamelo")
        onClicked: acts.page.openMenu("later", acts.entry, this)
    }
    Act {
        sign: "more"
        held: acts.page.menuFrom === this
        text: NgHistory.t("More", "Altro")
        onClicked: acts.page.openMenu("entry", acts.entry, this)
    }
    Act {
        sign: "clear"
        text: acts.entry.watch && acts.entry.live ? NgHistory.t("Ignore", "Ignora") : NgHistory.t("Remove", "Togli")
        onClicked: acts.page.takeAway(acts.entry)
    }
}
