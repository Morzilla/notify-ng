/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// What of the list is shown: some categories, only what is new, only what can be answered, one program, what he looks for. Nothing
// of it is remembered when the column closes: he would think that notifications were lost.

import QtQuick
import plasma.applet.org.morzilla.ngnotify

QtObject {
    id: sift

    // the categories that are on (none: all of them)
    property var kinds: ({})
    property bool fresh: false
    property bool todo: false
    property string program
    property string programName
    // the field for the search is there, and what is written in it
    property bool seeking: false
    property string asked

    readonly property string words: seeking ? asked.trim() : ""
    readonly property bool narrowed: Object.keys(kinds).length > 0 || fresh || todo || program.length > 0
    readonly property bool active: narrowed || words.length > 0
    // the list is to be made anew
    signal turned

    function reset() {
        kinds = {};
        fresh = todo = seeking = false;
        program = programName = asked = "";
    }
    function flip(kind: string) {
        const all = Object.assign({}, kinds);
        if (kind in all) {
            delete all[kind];
        } else {
            all[kind] = true;
        }
        kinds = all;
        turned();
    }
    // @p one: { category, program, fresh, todo, words }
    function sorts(one): bool {
        return (Object.keys(kinds).length === 0 || one.category in kinds) && (!program || one.program === program);
    }
    function lets(one): bool {
        return sorts(one) && (!fresh || one.fresh) && (!todo || one.todo) && (!words || NgHistory.matches(words, one.words));
    }
    // What he looks for, in the text where it is found (for a text in Text.StyledText)
    function lit(text: string): string {
        const plain = one => one.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        if (!words) {
            return plain(text);
        }
        // (letter by letter, so that each keeps its place without its accent)
        const letters = Array.from(text), bare = letters.map(one => one.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().slice(0, 1) || " ").join("");
        const on = [];
        for (const word of words.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().split(/\s+/)) {
            for (let at = bare.indexOf(word); word && at >= 0; at = bare.indexOf(word, at + word.length)) {
                for (let i = at; i < at + word.length; ++i) {
                    on[i] = true;
                }
            }
        }
        let out = "", open = false;
        letters.forEach((one, i) => {
            if (!!on[i] !== open) {
                open = !!on[i];
                out += open ? "<u><font color=\"" + NgLook.accent + "\">" : "</font></u>";
            }
            out += plain(one);
        });
        return open ? out + "</font></u>" : out;
    }
}
