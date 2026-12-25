/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import plasma.applet.org.kde.plasma.notifications

NgButton {
    required property int index
    required property Item owner
    readonly property var what: owner.entry.buttons[index] ?? ({})

    text: what.label ?? ""
    symbol: what.symbol ?? ""
    round: !!what.round
    strong: !!what.strong
    lock: !!what.lock
    hint: what.hint ?? ""
    enabled: !what.busy
    onClicked: owner.page.run(owner.entry, what)
}
