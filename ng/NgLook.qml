/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The colours and the measures of the history, the same as Menu NG's. Everything comes from the colour scheme: its text, its ground and the hue of
// its accent, made lighter or darker until it can be read on the glass.

pragma Singleton

import QtQuick
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Item {
    id: look

    // The open menu: the colours of the Plasma style are known only to what stands in a window
    property Item around: null

    readonly property color text: around ? around.Kirigami.Theme.textColor : "#eef3fa"
    // (a touch stronger than on the plain grounds the scheme is made for)
    readonly property color ink: dark ? mix(text, Qt.rgba(1, 1, 1, 1), 0.35) : mix(text, shine(hue, tinted ? 0.6 : 0, 0.07, 1), 0.6)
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
    readonly property real hue: hueOf(base)
    readonly property bool grey: base.hslSaturation < 0.15
    readonly property bool tinted: ThemeAccent.tinted && !grey
    readonly property real strength: grey ? 0 : Math.min(0.72, Math.max(0.5, base.hslSaturation))
    readonly property color accent: readable(Qt.hsla(hue, Math.min(1, strength * (dark ? 2 : 1.5)), dark ? 0.86 : 0.33, 1))
    readonly property color first: firstOf(base)
    readonly property color second: secondOf(base)
    readonly property color amber: readableOn(dark ? "#f4ad6b" : "#b85f14", hardest)

    // The glass (see glass.h) is that of the windows of Breeze NG, and so is what lies on it. Every number here is one of its
    // kstyle/breezehelper.cpp, or of Dolphin NG where it paints its own; the names of the functions are given. What is
    // behind it is blurred; if it is not, the windows are solid
    property bool blurred: true
    // (the opacity of the settings; without it the preset of the scheme: auroraWindowOpacity)
    readonly property real cover: blurred ? Math.max(10, (ThemeAccent.body < 0 ? (dark ? 60 : 40) : Math.max(10, ThemeAccent.body)) - (ThemeAccent.airy && dark ? 22 : 0)) / 100 : 1
    readonly property color sheet: Qt.alpha(ground, cover)
    // (renderAuroraLightsNow)
    readonly property real power: (dark ? 1 : 0.95) * ThemeAccent.lights
    readonly property color lamp: shine(hue, lampOf(base), dark ? 0.62 : 0.76, 1)
    readonly property color secondLamp: {
        const own = ThemeAccent.second;
        return own.a > 0 ? shine(own.hslHue < 0 ? hue : own.hslHue, lampOf(own), dark ? 0.64 : 0.78, 1) : shine(hue + 0.17, lampOf(base), dark ? 0.64 : 0.78, 1);
    }
    readonly property color frostWash: Qt.rgba(1, 1, 1, dark || power <= 0 ? 0 : Math.min(120, 2 * (ThemeAccent.body < 0 ? 40 : Math.max(10, ThemeAccent.body))) / 255)
    readonly property color tintWash: Qt.alpha(lamp, dark ? 0 : Math.min(1, 0.1 * power))
    readonly property int grain: power > 0 ? ThemeAccent.grain : 0

    // The dark of a light scheme, for lines and edges (Helper::ink)
    readonly property color slate: Qt.rgba(30 / 255, 42 / 255, 66 / 255, 1)
    readonly property color soft: readable(mix(ink, ground, dark ? 0.86 : 0.82))
    // The faint outline of light letters, as the Qt Quick pages of the theme have it (textShadows of its Kirigami plugin)
    readonly property bool halo: blurred && dark && (ThemeAccent.halo === 2 || ThemeAccent.halo === 1 && 1.05 / (light(over(sheet, Qt.rgba(1, 1, 1, 1))) + 0.05) < 4.5)
    // A card on the glass: its top, its foot, its hairline (renderAuroraPageCard, as in the pages of Settings NG)
    readonly property color trayTop: Qt.rgba(1, 1, 1, dark ? 18 / 255 : 115 / 255)
    readonly property color trayFoot: Qt.rgba(1, 1, 1, dark ? 18 / 255 : 56 / 255)
    readonly property color rim: Qt.rgba(1, 1, 1, dark ? 0.1 : 0.5)
    // What one writes in, and what one presses, each a pill of veil (renderAuroraPillField, renderButtonFrame): on dark glass
    // without an edge, on light glass frost with a hairline
    readonly property color frost: Qt.alpha(tinted ? mix(Qt.rgba(1, 1, 1, 1), shine(hue, chosenStrength, 0.52, 1), 0.9) : Qt.rgba(1, 1, 1, 1), 0.62)
    readonly property color control: dark ? Qt.rgba(1, 1, 1, 0.09) : frost
    readonly property color key: dark ? Qt.rgba(1, 1, 1, Math.min(0.9, 0.13 * ThemeAccent.buttonVeil / 7)) : frost
    readonly property color keyRim: dark ? "transparent" : Qt.alpha(slate, 0.12)
    readonly property color keyHover: dark ? Qt.rgba(1, 1, 1, Math.min(0.9, 0.13 * ThemeAccent.buttonVeil / 7 + 0.05)) : Qt.alpha(frost, 0.74)
    readonly property color hover: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.alpha(frost, 0.42)
    readonly property color line: dark ? Qt.rgba(1, 1, 1, 0.1) : Qt.alpha(slate, 0.15)
    // What is chosen, or what Enter opens: from the accent to the second colour across it (auroraSelection, auroraSecondOf),
    // and the letters on it (auroraSelectionText). With the keyboard on it, it has an edge
    readonly property real chosenStrength: fillOf(base)
    readonly property real secondHue: otherHue(hue, 0.17)
    readonly property color chosen: chosenOf(hue)
    readonly property color chosenEnd: chosenOf(secondHue)
    readonly property color chosenInk: ThemeAccent.full || dark ? "white" : readableOn(shine(hue, chosenStrength, 0.38, 1), light(over(chosen, laid)))
    readonly property color chosenEdge: Qt.alpha(accent, dark ? 0.85 : 0.75)
    // A menu over the page (menuSheet). In the same window nothing can blur the page under it: what it would let through of
    // the window's sheet is mixed in, and the page is covered
    readonly property color pop: {
        const own = mix(base, dark ? mix(ground, Qt.rgba(1, 1, 1, 1), 0.92) : Qt.rgba(1, 1, 1, 1), ThemeAccent.menuAccent / (dark ? 100 : 200));
        return Qt.alpha(mix(own, dark ? ground : over(frostWash, ground), ThemeAccent.menu / 100), 0.985);
    }
    readonly property color popRim: Qt.alpha(mix(pop, dark ? Qt.rgba(1, 1, 1, 1) : slate, dark ? 0.86 : 0.9), 0.92)
    readonly property color shade: dark ? Qt.rgba(0, 0, 0, 0.5) : Qt.alpha(slate, 0.3)
    // Over a middling grey: the bare glass, a card on it, and how light the ground is on which a text is hardest to read
    readonly property color grey50: Qt.rgba(0.5, 0.5, 0.5, 1)
    readonly property color bare: over(frostWash, over(sheet, grey50))
    readonly property color laid: over(trayTop, bare)
    readonly property real hardest: {
        return dark ? light(laid) : light(bare);
    }
    // Under a text in white: what is selected in a field
    readonly property color plateFirst: plateOf(base)

    // The knob of a switch that is on
    readonly property color knob: shine(hue, tint(0.7), 0.97, 0.94)

    // The colour of each category: of its sign on the rail and of its button over the list. (At least 3:1 on the glass)
    // (two lists, not one that depends on `dark`: made while the first popup asks for a colour, that one stayed empty on a dark
    // scheme, and every sign was white)
    readonly property var darkKinds: ({ messages: "#7ccbff", mail: "#c4b0ff", files: "#86dcae", calendar: "#ffa6c8", jobs: "#f0cd7a", system: "#bfcbe2", web: "#7fdcd6" })
    readonly property var lightKinds: ({ messages: "#0a5c9c", mail: "#6239b8", files: "#14633e", calendar: "#a3255a", jobs: "#7a4d00", system: "#44516c", web: "#0b5b62" })
    function kindColor(id: string): color {
        const kinds = dark ? darkKinds : lightKinds;
        return kinds?.[id] ?? kinds?.system ?? "transparent";
    }

    // The hue of the other end of a gradient: the second colour of Breeze NG's settings, or, if none was chosen or it is so
    // close to the accent that no gradient would show, the one `next` to it (Helper::auroraSecondHue)
    function otherHue(hue: real, next: real): real {
        const own = ThemeAccent.second.hslHue;
        const apart = Math.abs(own - hue);
        return own >= 0 && Math.min(apart, 1 - apart) > 0.05 ? own : (hue + next) % 1;
    }

    // A grey accent makes a grey glass
    function tint(saturation: real): real {
        return grey ? Math.min(saturation, 0.06) : saturation;
    }

    function shine(hue: real, saturation: real, lightness: real, alpha: real): color {
        return Qt.hsla(hue % 1, saturation, lightness, alpha);
    }

    // The colour of that hue which is as bright to the eye as asked (its luminance, as light() gives it)
    function lit(hue: real, saturation: real, bright: real, alpha: real): color {
        let low = 0;
        let high = 1;
        for (let i = 0; i < 12; ++i) {
            const middle = (low + high) / 2;
            if (light(Qt.hsla(hue % 1, saturation, middle, 1)) < bright) {
                low = middle;
            } else {
                high = middle;
            }
        }
        return Qt.hsla(hue % 1, saturation, low, alpha);
    }

    function chosenOf(hue: real): color {
        if (ThemeAccent.full) {
            return shine(hue, chosenStrength, dark ? 0.54 : 0.52, 1);
        }
        return dark ? shine(hue, chosenStrength, 0.66, 0.34) : over(shine(hue, chosenStrength, 0.52, 0.22), Qt.rgba(1, 1, 1, 0.55));
    }

    // How strong the colour of a light is
    function lampOf(base: color): real {
        return base.hslSaturation < 0.15 ? base.hslSaturation : Math.min(0.95, Math.max(0.6, base.hslSaturation * 1.4));
    }
    function hueOf(base: color): real {
        return base.hslHue < 0 ? 0.58 : base.hslHue;
    }
    function fillOf(base: color): real {
        return base.hslSaturation < 0.15 ? base.hslSaturation : Math.min(0.9, Math.max(0.55, base.hslSaturation * 1.3));
    }

    // The two ends of a gradient in the accent, with white drawings on it. (The button in the panel asks for its own: there
    // the colours are others)
    function firstOf(base: color): color {
        return lit(hueOf(base), fillOf(base), 0.27, 1);
    }
    function secondOf(base: color): color {
        return lit(otherHue(hueOf(base), 0.17), fillOf(base), 0.27, 1);
    }
    function plateOf(base: color): color {
        return lit(hueOf(base), fillOf(base), 0.15, 1);
    }
    function plateEndOf(base: color): color {
        return lit(otherHue(hueOf(base), 0.17), fillOf(base), 0.15, 1);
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

    // At least 4.5:1 on the glass and on what lies on it
    function readable(c: color): color {
        return readableOn(c, hardest);
    }
    // @p under: how light the ground is
    function readableOn(c: color, under: real): color {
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
