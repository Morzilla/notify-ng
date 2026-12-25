/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import plasma.applet.org.kde.plasma.notifications

Text {
    property bool small: false

    color: small ? NgLook.soft : NgLook.ink
    font.family: NgLook.family
    font.pixelSize: NgLook.px(small ? 12 : 13)
    elide: Text.ElideRight
    maximumLineCount: 1
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
    // (without a step of the screen in between, the letters of the system are the sharper ones)
    renderType: Screen.devicePixelRatio % 1 === 0 ? Text.NativeRendering : Text.QtRendering
}
