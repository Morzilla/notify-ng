/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// How fast a job went, from its start: a speed for each hundredth of its bytes. It belongs to the job and not to its card,
// so that the column opened half way shows what came before.

import QtQml

QtObject {
    id: track

    property var values: []
    // the highest of them, the one of now, and how far the job is (in hundredths of its bytes)
    property real top: 0
    property real speed: 0
    readonly property int reached: values.length - 1
    readonly property bool drawn: values.length >= 3 && top > 0

    function put(processed: real, total: real, now: real) {
        speed = now;
        if (total <= 0 || now <= 0) {
            return;
        }
        const at = Math.min(100, Math.floor(processed / total * 100)), steps = at - Math.max(0, reached);
        if (steps <= 0) {
            return;
        }
        // (the speed that is told jumps at every file: a running mean of it)
        const from = values.length > 0 ? values[reached] : now, next = from * 0.55 + now * 0.45;
        const list = values.length > 0 ? values.slice() : [from];
        for (let i = 1; i <= steps; ++i) {
            list.push(from + (next - from) * i / steps);
        }
        top = Math.max(top, from, next);
        values = list;
    }
}
