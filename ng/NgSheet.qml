/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What is in the window of the column: the glass of Menu NG, the heading, and the list with "do not disturb" at its foot.

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import plasma.applet.org.morzilla.ngnotify

FocusScope {
    id: sheet

    required property ColumnWindow frame
    required property NgRows rows
    required property NotificationManager.Settings settings
    readonly property int clearable: column.clearable

    signal closeRequested
    signal settingsRequested
    signal modeChosen(bool reserves)
    signal breadthAsked(real breadth)
    signal breadthChosen
    signal breadthReset

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    Accessible.role: Accessible.Pane
    Accessible.name: NgHistory.t("Notifications", "Notifiche")

    function keep() {
        column.keeping = !column.keeping;
    }
    // the keyboard comes in at the first thing there is
    function enter(keyed: bool) {
        column.enter(keyed);
    }
    Binding {
        target: NgLook
        property: "ratio"
        value: sheet.frame.ratio
        when: sheet.frame.shown
        restoreMode: Binding.RestoreNone
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Slash || event.matches(StandardKey.Find)) {
            seek();
        } else if (event.matches(StandardKey.Undo)) {
            column.undo();
        } else {
            return;
        }
        event.accepted = true;
    }
    function seek() {
        column.seek();
        search.enter();
        // (a page that closes gives the keyboard back to the list)
        Qt.callLater(search.enter);
    }
    Keys.onEscapePressed: {
        if (column.browsing) {
            column.browsing = false;
        } else if (column.sift.seeking) {
            column.endSeek();
        } else if (column.keeping) {
            column.keeping = false;
        } else {
            closeRequested();
        }
    }

    // The window is larger than this by the margins of the Plasma style: the glass goes up to its edge
    readonly property rect whole: round.active ? Qt.rect(round.outline.x - frame.leftPadding, round.outline.y - frame.topPadding, round.outline.width, round.outline.height)
        : Qt.rect(-frame.leftPadding, -frame.topPadding, frame.width, frame.height)

    RoundWindow {
        id: round
        radius: NgLook.px(30)
        shade: NgLook.shade
        blur: 48
        drop: 14
    }
    WindowShape {
        id: shape
        imagePath: "dialogs/background"
    }
    GlassLight {
        x: sheet.whole.x
        y: sheet.whole.y
        width: sheet.whole.width
        height: sheet.whole.height
        radius: round.active ? round.radius : shape.radius
        // (the style paints its own ground where the shape is its own: what is missing is added)
        sheet: round.active ? NgLook.sheet : Qt.alpha(NgLook.sheet, Math.max(0, 1 - (1 - NgLook.cover) / Math.max(0.01, 1 - shape.ground.a)))
        frost: NgLook.frostWash
        tint: NgLook.tintWash
        first: NgLook.lamp
        second: NgLook.secondLamp
        firstPower: NgLook.power * ThemeAccent.firstLight
        secondPower: NgLook.power * ThemeAccent.secondLight
        mirrored: ThemeAccent.accentRight
        grain: NgLook.grain
        dark: NgLook.dark
        thickness: ThemeAccent.thickness
        accent: NgLook.base
        secondAccent: ThemeAccent.second
    }
    Binding {
        target: NgLook
        property: "blurred"
        value: !round.active || round.blurred
    }
    Rectangle {
        x: sheet.whole.x
        y: sheet.whole.y
        width: sheet.whole.width
        height: sheet.whole.height
        visible: round.active
        radius: round.radius
        color: "transparent"
        border.width: 1
        border.color: NgLook.rim
    }

    Item {
        x: -sheet.frame.leftPadding
        y: -sheet.frame.topPadding
        width: sheet.frame.width
        height: sheet.frame.height

        RowLayout {
            id: head
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: NgLook.px(20)
                rightMargin: NgLook.px(14)
                topMargin: NgLook.px(14)
            }
            spacing: NgLook.px(2)
            // (its place stays, the search is there)
            opacity: search.visible ? 0 : 1
            enabled: !search.visible

            NgLabel {
                Layout.fillWidth: true
                text: NgHistory.t("Notifications", "Notifiche")
                font.pixelSize: NgLook.px(18)
                // (a longer word is a little smaller, not cut)
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: NgLook.px(14)
                font.weight: Font.DemiBold
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            NgButton {
                round: true
                bare: true
                visible: !column.empty && !column.aside
                symbol: "sign-search"
                text: NgHistory.t("Search", "Cerca")
                hint: "Ctrl+F"
                onClicked: sheet.seek()
            }
            NgButton {
                round: true
                bare: true
                visible: column.clearable > 0 && !column.aside
                symbol: "edit-clear-history-symbolic"
                // (what still waits for him stays)
                text: NgHistory.t("Clear what is over", "Togli quello che è finito") + (column.sift.active ? ", " + NgHistory.t("only those you see", "solo di quelle che vedi") : "")
                onClicked: {
                    column.clear();
                    column.enter(false);
                }
            }
            NgButton {
                round: true
                bare: !column.keeping
                strong: column.keeping
                symbol: "view-history-symbolic"
                text: NgHistory.t("What is kept…", "Che cosa resta…")
                onClicked: sheet.keep()
            }
            NgButton {
                round: true
                bare: true
                symbol: "configure-symbolic"
                text: NgHistory.t("Settings…", "Impostazioni…")
                onClicked: sheet.settingsRequested()
            }
            NgModes {
                reserves: sheet.frame.reserves
                mirrored: sheet.frame.onLeft
                onChosen: reserves => sheet.modeChosen(reserves)
            }
            NgButton {
                round: true
                bare: true
                // (in both ways: if it came and went, the switch would move away from under the pointer)
                symbol: "window-close-symbolic"
                text: NgHistory.t("Close", "Chiudi")
                onClicked: sheet.closeRequested()
            }
        }

        NgSearch {
            id: search
            visible: column.sift.seeking && !column.browsing
            enabled: visible
            anchors {
                left: head.left
                right: head.right
                leftMargin: -NgLook.px(6)
                verticalCenter: head.verticalCenter
            }
            Connections {
                target: column.sift
                function onSeekingChanged() {
                    if (!column.sift.seeking) {
                        search.text = "";
                    }
                }
            }
            onAsked: words => column.lookFor(words)
            onEnded: column.endSeek()
            onDown: column.enter(true)
        }

        NgColumn {
            id: column
            anchors {
                left: parent.left
                right: parent.right
                top: head.bottom
                bottom: parent.bottom
                topMargin: NgLook.px(8)
                leftMargin: NgLook.px(2)
                rightMargin: NgLook.px(2)
                bottomMargin: NgLook.px(4)
            }
            focus: true
            rows: sheet.rows
            settings: sheet.settings
            shown: sheet.frame.shown
        }
        NgGrip {
            height: parent.height
            frame: sheet.frame
            onAsked: breadth => sheet.breadthAsked(breadth)
            onFinished: sheet.breadthChosen()
            onResetRequested: sheet.breadthReset()
        }
    }
}
