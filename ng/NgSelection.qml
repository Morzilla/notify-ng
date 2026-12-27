/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What is chosen, or on: from the accent to the second colour across it.

import QtQuick
import plasma.applet.org.morzilla.ngnotify

Rectangle {
    id: selection

    // The keyboard is on it
    property bool edged: false

    property color from: NgLook.chosen
    property color to: NgLook.chosenEnd

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop {
            position: 0
            color: selection.from
        }
        GradientStop {
            position: 1
            color: selection.to
        }
    }
    border.width: edged ? Math.max(1, NgLook.px(1.5)) : 1
    border.color: edged ? NgLook.chosenEdge : NgLook.chosenRim
}
