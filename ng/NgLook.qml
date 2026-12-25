/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The colours and the measures of the history, the same as Menu NG's. Everything comes from the colour scheme: its text, its ground and the hue of
// its accent, made lighter or darker until it can be read on the glass.

pragma Singleton

import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: look

    // The open menu: the colours of the Plasma style are known only to what stands in a window
    property Item around: null

    readonly property color text: around ? around.Kirigami.Theme.textColor : "#eef3fa"
    // (a touch stronger than on the plain grounds the scheme is made for)
    readonly property color ink: dark ? mix(text, Qt.rgba(1, 1, 1, 1), 0.35) : mix(text, Qt.rgba(0.04, 0.09, 0.18, 1), 0.6)
    readonly property color ground: around ? around.Kirigami.Theme.backgroundColor : "#27292d"
    readonly property bool dark: light(text) > light(ground)
    readonly property string family: letters.family
    // the scale of the screen the column is on
    property real ratio: 1

    // The mock-up is drawn for a text of 10 points; with larger letters everything grows with them
    readonly property font letters: around ? around.Kirigami.Theme.defaultFont : Qt.application.font
    readonly property real zoom: Math.min(1.7, Math.max(1, letters.pointSizeF > 0 ? letters.pointSizeF / 10 : letters.pixelSize / 13.3))

    // The accent of the scheme. Plasma's activeTextColor is the plain highlight, too dark for a text on dark glass
    readonly property color base: around ? around.Kirigami.Theme.highlightColor : "#4f7fb0"
    readonly property real hue: Math.max(0, base.hslHue)
    readonly property real strength: base.hslSaturation < 0.08 ? 0 : Math.min(0.72, Math.max(0.5, base.hslSaturation))
    readonly property color accent: readable(Qt.hsla(hue, Math.min(1, strength * (dark ? 2 : 1.5)), dark ? 0.86 : 0.33, 1), dark ? 0.108 : 0.55)
    readonly property color first: firstOf(base)
    readonly property color second: secondOf(base)
    readonly property color amber: readable(dark ? "#f4ad6b" : "#b85f14", dark ? 0.09 : 0.72)

    // The light in the glass: a ground, so that the small texts can be read over a white page too (NgSheet gives it
    // to the window), and three lights. The mock-up is drawn for a blue accent; the others are as far from the accent as there
    readonly property color veil: dark ? near(22, 0.45, 0.13, 0.68) : near(12, 0.62, 0.93, 0.45)
    readonly property color sky: dark ? near(10, 1, 0.69, 0.34) : near(5, 1, 0.79, 0.42)
    readonly property color glow: dark ? near(88, 0.5, 0.62, 0.26) : near(164, 1, 0.81, 0.34)
    readonly property color dusk: dark ? near(55, 0.78, 0.67, 0.30) : near(47, 0.8, 0.82, 0.38)

    readonly property color soft: dark ? mix(ink, near(11, 0.45, 0.8, 1), 0.5) : mix(ink, near(14, 0.3, 0.5, 1), 0.7)
    // A tray of glass: its top, its foot, its rim, and the light on its upper edge
    readonly property color trayTop: dark ? near(13, 1, 0.9, 0.15) : Qt.rgba(1, 1, 1, 0.5)
    readonly property color trayFoot: dark ? near(13, 1, 0.9, 0.075) : Qt.rgba(1, 1, 1, 0.28)
    readonly property color rim: dark ? near(13, 1, 0.93, 0.22) : Qt.rgba(1, 1, 1, 0.66)
    readonly property color lip: dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.5)
    readonly property color control: dark ? near(13, 1, 0.91, 0.1) : Qt.rgba(1, 1, 1, 0.4)
    readonly property color hover: dark ? near(13, 1, 0.92, 0.13) : near(14, 0.76, 0.7, 0.16)
    readonly property color line: dark ? near(13, 1, 0.92, 0.14) : near(12, 0.37, 0.37, 0.18)
    readonly property color keyGround: dark ? near(20, 0.5, 0.1, 0.4) : Qt.rgba(1, 1, 1, 0.5)
    // What is chosen, or what Enter opens. On dark glass it can only be a little lighter than its ground, or its text could
    // not be read over a white window: a thin rim helps. With the keyboard on it, it has a stronger edge
    readonly property color chosen: dark ? near(12, 0.95, 0.73, 0.25) : near(12, 0.75, 0.64, 0.22)
    // (a pill that is on lies among others that are brighter than the ground: on light glass it needs more than a shade)
    readonly property color pillOn: dark ? chosen : near(14, 0.75, 0.62, 0.4)
    readonly property color chosenRim: dark ? near(13, 1, 0.93, 0.18) : Qt.rgba(1, 1, 1, 0.4)
    readonly property color chosenEdge: Qt.alpha(accent, dark ? 0.85 : 0.75)
    // Cards over the page: nearly opaque, or what is under them could be read through them
    readonly property color popFirst: dark ? near(18, 0.4, 0.27, 0.985) : near(10, 0.7, 0.935, 0.985)
    readonly property color popSecond: dark ? near(40, 0.34, 0.245, 0.985) : near(40, 0.7, 0.925, 0.985)
    readonly property color shade: dark ? Qt.rgba(0.02, 0.03, 0.12, 0.5) : Qt.rgba(0.16, 0.2, 0.43, 0.3)
    readonly property color drop: dark ? Qt.rgba(0.016, 0.027, 0.1, 0.42) : Qt.rgba(0.2, 0.24, 0.47, 0.24)

    // The colour of each category: of its sign on the rail and of its button over the list. (At least 4.5:1 on the glass, as the text)
    readonly property var kinds: dark ? ({ messages: "#7ccbff", mail: "#c4b0ff", files: "#86dcae", calendar: "#ffa6c8", jobs: "#f0cd7a", system: "#bfcbe2", web: "#7fdcd6" })
        : ({ messages: "#0a5c9c", mail: "#6239b8", files: "#14633e", calendar: "#a3255a", jobs: "#7a4d00", system: "#44516c", web: "#0b5b62" })
    function kindColor(id: string): color {
        return kinds[id] ?? kinds.system;
    }

    // The way round the circle of the colours: from a blue accent to the violets, from an orange one to the reds. The
    // other way there would be greens and mustards
    function turnOf(hue: real): int {
        return hue < 0.19 || hue > 0.93 ? -1 : 1;
    }

    function near(degrees: real, saturation: real, lightness: real, alpha: real): color {
        return Qt.hsla((hue + turnOf(hue) * degrees / 360 + 1) % 1, strength > 0 ? saturation : 0, lightness, alpha);
    }

    // The two ends of a gradient in the accent. (The button in the panel asks for its own: there the colours are others)
    function firstOf(base: color): color {
        return Qt.hsla(Math.max(0, base.hslHue), base.hslSaturation < 0.08 ? 0 : Math.min(0.72, Math.max(0.5, base.hslSaturation)), 0.61, 1);
    }
    function secondOf(base: color): color {
        const from = Math.max(0, base.hslHue);
        return Qt.hsla((from + turnOf(from) * 0.125 + 1) % 1, base.hslSaturation < 0.08 ? 0 : 0.48, 0.64, 1);
    }

    function px(n: real): int {
        return Math.round(n * zoom);
    }

    // {name: value} of [[name, value]...]
    function dict(pairs): var {
        const all = {};
        pairs.forEach(pair => all[pair[0]] = pair[1]);
        return all;
    }

    function mix(a: color, b: color, part: real): color {
        return Qt.rgba(a.r * part + b.r * (1 - part), a.g * part + b.g * (1 - part), a.b * part + b.b * (1 - part), 1);
    }

    // One colour of glass laid on another
    function over(top: color, under: color): color {
        const a = top.a + under.a * (1 - top.a);
        const part = (t, u) => a > 0 ? (t * top.a + u * under.a * (1 - top.a)) / a : 0;
        return Qt.rgba(part(top.r, under.r), part(top.g, under.g), part(top.b, under.b), a);
    }

    function light(c: color): real {
        const line = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * line(c.r) + 0.7152 * line(c.g) + 0.0722 * line(c.b);
    }

    // At least 4.5:1 on a card on the glass, even over a white window (a black one, for the light scheme). @p under: how light
    // the card is
    function readable(c: color, under: real): color {
        for (let i = 0; i < 20; ++i) {
            const l = light(c);
            if ((Math.max(l, under) + 0.05) / (Math.min(l, under) + 0.05) >= 4.6) {
                break;
            }
            c = Qt.hsla(Math.max(0, c.hslHue), c.hslSaturation, Math.min(1, Math.max(0, c.hslLightness + (dark ? 0.03 : -0.03))), 1);
        }
        return c;
    }
}
