/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// The captures of the screen: one large, with what one can do with it, and all of them below.

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

FocusScope {
    id: shots

    required property Item page
    required property NgCaptures captures
    signal finished

    // the one that is large
    property string chosen
    readonly property var shot: captures.byId[chosen] ?? ({ id: "", at: 0, title: "", url: "", uuid: "", video: false, gone: true })
    // those of the entry he came from
    property var marked: ({})
    // what was just done with it, instead of the words of its button for a moment
    property string did
    property string problem
    property bool syncing: false
    // where the one he takes away is, for the next
    property int next: -1
    // What he takes away is only out of sight at first, and goes for good after a moment: until then he can have it back
    property var removed: null
    // { its id: true }, also of those that have gone just now
    property var hidden: ({})
    readonly property int gone: Math.max(0, captures.lost - captures.all.filter(shot => shot.gone && !shot.coming && (shot.id === chosen || shot.id in hidden)).length)

    function t(english: string, italian: string): string {
        return NgHistory.t(english, italian);
    }

    // @p mine: the captures of the entry he came from, the latest first
    function begin(mine) {
        const all = {};
        mine.forEach(shot => all[shot.id] = true);
        marked = mine.length > 1 || captures.there.length > 1 ? all : {};
        did = problem = "";
        next = -1;
        settle();
        hidden = {};
        chosen = (mine.find(shot => !shot.gone) ?? mine[0] ?? captures.there[0])?.id ?? "";
        renew();
        grid.positionViewAtIndex(Math.max(0, grid.currentIndex), GridView.Center);
    }
    function enter(keyed: bool) {
        (grid.count > 0 ? grid : back).forceActiveFocus(keyed ? Qt.TabFocusReason : Qt.OtherFocusReason);
    }
    function renew() {
        const ids = captures.there.map(shot => shot.id).filter(id => !(id in hidden)), here = grid.activeFocus;
        syncing = true;
        page.sync(list, ids);
        if (!ids.includes(chosen) && (next >= 0 || chosen in hidden || !(chosen in captures.byId))) {
            chosen = ids[Math.min(Math.max(0, next), ids.length - 1)] ?? "";
        }
        if (ids.includes(chosen)) {
            next = -1;
        }
        grid.currentIndex = ids.indexOf(chosen);
        syncing = false;
        if (here && ids.length === 0) {
            (undo.visible ? undo : back).forceActiveFocus(Qt.OtherFocusReason);
        }
    }
    Connections {
        target: shots.captures
        enabled: shots.visible
        function onThereChanged() {
            shots.renew();
        }
    }
    Connections {
        target: NgClips
        enabled: shots.visible
        function onSaved(uuid, url, problem) {
            shots.problem = problem ? shots.t("It could not be saved: %1", "Non è stata salvata: %1").arg(problem) : "";
            if (!problem) {
                shots.say("save");
            }
        }
        function onCopied(what, done) {
            if (what === (shots.shot.uuid || String(shots.shot.url))) {
                shots.problem = done ? "" : shots.t("It could not be copied: the picture is not there any more", "Non è stata copiata: l’immagine non c’è più");
                if (done) {
                    shots.say("copy");
                }
            }
        }
    }
    onChosenChanged: {
        did = "";
        problem = "";
    }
    function say(what: string) {
        did = what;
        quiet.restart();
    }
    Timer {
        id: quiet
        interval: 1800
        onTriggered: shots.did = ""
    }

    // --- what one does with it

    // the file it is in, also one that it was saved to from here
    readonly property url file: {
        did;
        const saved = shot.uuid ? NgClips.savedAs(shot.uuid) : shot.url;
        return String(saved) && NgHistory.exists(saved) ? saved : "";
    }
    function open(shot) {
        if (!shot.gone && !broken) {
            NgClips.open(shot.url, !shot.video);
        }
    }
    function copy() {
        if (shot.uuid) {
            NgClips.copy(shot.uuid);
        } else {
            NgClips.copyFile(shot.url, !shot.video);
        }
    }
    function takeAway(shot) {
        if (!shot.id || shot.id in hidden) {
            return;
        }
        settle();
        next = Math.max(0, grid.currentIndex);
        removed = shot;
        hidden = Object.assign({ [shot.id]: true }, hidden);
        regret.restart();
        renew();
    }
    // for good
    function settle() {
        const shot = removed ? captures.byId[removed.id] : null, had = undo.activeFocus;
        regret.stop();
        removed = null;
        if (shot) {
            page.takeShot(shot);
        }
        if (had && visible) {
            enter(false);
        }
    }
    function bringBack() {
        if (!removed) {
            return;
        }
        const id = removed.id, all = Object.assign({}, hidden);
        delete all[id];
        regret.stop();
        removed = null;
        hidden = all;
        next = -1;
        chosen = id;
        renew();
        enter(false);
    }
    onVisibleChanged: {
        if (!visible) {
            settle();
        }
    }
    Timer {
        id: regret
        interval: 7000
        // (not while he is at it)
        onTriggered: undo.hovered ? restart() : shots.settle()
    }
    // "Oggi alle 16:41"
    function moment(shot): string {
        return shot.at > 0 ? t("%1 at %2", "%1 alle %2").arg(NgHistory.day(shot.at)).arg(NgHistory.clock(shot.at)) : "";
    }
    function sizeOf(shot): size {
        NgClips.measures;
        const size = shot.gone || shot.video ? Qt.size(0, 0) : NgClips.sizeOf(shot.url);
        return size.width > 0 ? size : Qt.size(0, 0);
    }
    function pixels(size): string {
        return size.width > 0 ? size.width + " × " + size.height : "";
    }
    function placeOf(shot): string {
        return shot.uuid ? t("in the clipboard", "negli appunti") : decodeURIComponent(String(shot.url)).split("/").pop();
    }

    // (a picture that is there and cannot be read)
    readonly property bool broken: {
        NgClips.measures;
        return !shot.gone && !shot.video && NgClips.sizeOf(shot.url).width < 0;
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Delete) {
            // (held down it would empty the page)
            if (!event.isAutoRepeat) {
                takeAway(shot);
            }
        } else if (event.matches(StandardKey.Undo) && removed) {
            bringBack();
        } else if (event.matches(StandardKey.Copy) && !shot.gone && !broken) {
            copy();
        } else {
            return;
        }
        event.accepted = true;
    }

    ColumnLayout {
        id: top
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        spacing: NgLook.px(8)

        RowLayout {
            id: head
            spacing: NgLook.px(8)
            NgButton {
                id: back
                round: true
                bare: true
                symbol: "go-previous-symbolic"
                text: shots.t("Back", "Indietro")
                onClicked: shots.finished()
            }
            NgLabel {
                Layout.fillWidth: true
                text: shots.t("Captures", "Catture")
                font.weight: Font.DemiBold
                font.pixelSize: NgLook.px(14)
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            NgLabel {
                visible: undo.visible
                small: true
                color: NgLook.soft
                text: shots.t("Removed", "Tolta")
            }
            NgButton {
                id: undo
                visible: !!shots.removed
                symbol: "edit-undo-symbolic"
                text: shots.t("Undo", "Annulla")
                Accessible.name: shots.t("Undo: bring the capture back", "Annulla: rimetti la cattura")
                onClicked: shots.bringBack()
            }
        }

        // the one he looks at, whole
        Rectangle {
            id: stage
            Layout.fillWidth: true
            // (with large letters on a small screen it makes room for one row of the others at least)
            readonly property real others: head.implicitHeight + (about.visible ? about.implicitHeight + actions.implicitHeight + 2 * top.spacing : 0) + top.spacing + grid.anchors.topMargin + grid.cellHeight + NgLook.px(22)
            Layout.preferredHeight: Math.round(Math.max(NgLook.px(54), Math.min(NgLook.px(224), shots.height * 0.36, shots.height - others)))
            radius: NgLook.px(16)
            color: NgLook.control
            border.width: 1
            border.color: NgLook.keyRim
            readonly property size pixels: shots.sizeOf(shots.shot)
            readonly property real roomX: width - NgLook.px(12)
            readonly property real roomY: height - NgLook.px(12)
            // (a small one is not blown up. Until it is measured, all the room is its)
            readonly property real part: pixels.width > 0 ? Math.min(1 / NgLook.ratio, roomX / pixels.width, roomY / pixels.height) : 0
            // (a recording is known by its preview, which is small)
            readonly property size film: shots.shot.video ? large.natural : Qt.size(0, 0)
            readonly property real filmPart: film.width > 0 ? Math.min(roomX / film.width, roomY / film.height) : 0

            NgPicture {
                id: large
                anchors.centerIn: parent
                width: stage.part > 0 ? Math.max(NgLook.px(8), Math.round(stage.pixels.width * stage.part)) : stage.filmPart > 0 ? Math.round(stage.film.width * stage.filmPart) : stage.roomX
                height: stage.part > 0 ? Math.max(NgLook.px(8), Math.round(stage.pixels.height * stage.part)) : stage.filmPart > 0 ? Math.round(stage.film.height * stage.filmPart) : stage.roomY
                visible: !shots.shot.gone && (stage.part > 0 || shots.shot.video)
                direct: !shots.shot.video
                video: shots.shot.video
                url: shots.visible && !shots.shot.gone ? shots.shot.url : ""
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: shots.open(shots.shot)
                }
                DragHandler {
                    target: null
                    onActiveChanged: {
                        if (active) {
                            NgClips.drag(large, shots.shot.uuid, shots.shot.url);
                        }
                    }
                }
            }
            NgLabel {
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    margins: NgLook.px(20)
                }
                visible: shots.shot.gone || shots.broken
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 4
                color: NgLook.soft
                text: !shots.shot.id ? shots.t("No captures", "Nessuna cattura")
                    : shots.broken ? shots.t("The picture cannot be read.", "L’immagine non si può leggere.")
                    : shots.shot.coming ? shots.t("It is on its way…", "Sta arrivando…")
                    : shots.shot.url ? shots.t("The file is no longer there.", "Il file non c’è più.")
                    : NgClips.there ? shots.t("It is no longer in the clipboard’s history.", "Non è più nella cronologia degli appunti.")
                    : shots.t("The clipboard’s history is off.", "La cronologia degli appunti è spenta.")
            }
        }
        ColumnLayout {
            id: about
            visible: !!shots.shot.id
            Layout.leftMargin: NgLook.px(4)
            Layout.rightMargin: NgLook.px(4)
            spacing: 0
            NgLabel {
                Layout.fillWidth: true
                text: shots.moment(shots.shot)
                font.weight: Font.DemiBold
            }
            NgLabel {
                Layout.fillWidth: true
                small: true
                // (the name of a file says what it is, and is long)
                text: shots.problem || [shots.shot.uuid || shots.shot.gone || shots.shot.video ? shots.shot.title : "", shots.pixels(stage.pixels), shots.shot.gone ? "" : shots.placeOf(shots.shot)].filter(Boolean).join("  ·  ")
                color: shots.problem ? NgLook.amber : NgLook.soft
                elide: shots.problem ? Text.ElideRight : Text.ElideMiddle
            }
        }
        RowLayout {
            id: actions
            visible: !!shots.shot.id
            spacing: NgLook.px(8)
            NgButton {
                visible: !shots.shot.gone && !shots.broken
                strong: true
                symbol: shots.did === "copy" ? "checkmark-symbolic" : "edit-copy-symbolic"
                text: shots.did === "copy" ? shots.t("Copied", "Copiata") : shots.t("Copy", "Copia")
                onClicked: shots.copy()
            }
            NgButton {
                visible: !shots.shot.gone && !shots.broken && !String(shots.file)
                symbol: "document-save-symbolic"
                text: shots.t("Save", "Salva")
                hint: shots.t("In Spectacle’s folder", "Nella cartella di Spectacle")
                onClicked: NgClips.save(shots.shot.uuid)
            }
            NgButton {
                visible: !shots.shot.gone && !!String(shots.file)
                symbol: shots.did === "save" ? "checkmark-symbolic" : "folder-symbolic"
                text: shots.did === "save" ? shots.t("Saved", "Salvata") : shots.t("In its folder", "Nella cartella")
                onClicked: NgHistory.showInFolder(shots.file)
            }
            Item {
                Layout.fillWidth: true
            }
            NgButton {
                round: true
                bare: true
                symbol: shots.shot.uuid ? "edit-delete-remove-symbolic" : "window-close-symbolic"
                // (a file stays where it is)
                text: shots.shot.uuid ? shots.t("Remove, also from the clipboard’s history", "Togli, anche dalla cronologia degli appunti") : shots.t("Remove from the list", "Togli dall’elenco")
                onClicked: shots.takeAway(shots.shot)
            }
        }
    }

    ListModel {
        id: list
    }
    GridView {
        id: grid
        anchors {
            left: parent.left
            right: parent.right
            top: top.bottom
            bottom: parent.bottom
            // (room for the ring of the chosen one: the pictures stand under the large one all the same)
            leftMargin: -ring
            rightMargin: -ring
            topMargin: NgLook.px(10) - ring
        }
        readonly property int ring: NgLook.px(4)
        readonly property int columns: Math.max(2, Math.round(width / NgLook.px(125)))
        readonly property real air: NgLook.px(2)
        // (the last of a row has no air after it)
        readonly property real tile: Math.floor((width - (columns - 1) * air) / columns)
        cellWidth: Math.floor((width + air) / columns)
        cellHeight: Math.round(tile * 0.64) + ring + NgLook.px(26)
        rightMargin: -air
        focus: true
        clip: true
        model: list
        boundsBehavior: Flickable.StopAtBounds
        pixelAligned: true
        keyNavigationEnabled: true
        activeFocusOnTab: true
        cacheBuffer: cellHeight * 2
        // (clear of the edges, where it fades out)
        highlightRangeMode: GridView.ApplyRange
        preferredHighlightBegin: Math.min(NgLook.px(16), Math.max(0, height - cellHeight))
        preferredHighlightEnd: Math.max(preferredHighlightBegin + cellHeight, height - NgLook.px(30))
        highlightMoveDuration: Kirigami.Units.longDuration
        onCurrentIndexChanged: {
            if (!shots.syncing && currentIndex >= 0 && currentIndex < count) {
                shots.chosen = list.get(currentIndex).key;
            }
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                currentIndex = event.key === Qt.Key_Home ? 0 : count - 1;
                event.accepted = true;
            } else if (currentIndex < 0 && count > 0 && [Qt.Key_Down, Qt.Key_Right].includes(event.key)) {
                currentIndex = 0;
                event.accepted = true;
            }
        }
        layer.enabled: edges.needed
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: edges
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        Kirigami.WheelHandler {
            target: grid
        }
        footer: Item {
            width: grid.width
            implicitHeight: lost.visible ? lost.implicitHeight + NgLook.px(16) : 0
            NgLabel {
                id: lost
                y: NgLook.px(4)
                x: NgLook.px(4)
                width: parent.width - 2 * x
                small: true
                horizontalAlignment: grid.count === 0 ? Text.AlignHCenter : Text.AlignLeft
                visible: shots.gone > 0
                wrapMode: Text.Wrap
                maximumLineCount: 3
                text: grid.count === 0 ? shots.gone === 1 ? shots.t("One is no longer there.", "Una non c’è più.") : shots.t("%1 are no longer there.", "%1 non ci sono più.").arg(shots.gone)
                    : shots.gone === 1 ? shots.t("One more is no longer there.", "Un’altra non c’è più.") : shots.t("%1 more are no longer there.", "Altre %1 non ci sono più.").arg(shots.gone)
            }
        }
        delegate: T.AbstractButton {
            id: small
            required property string key
            required property int index
            readonly property var shot: shots.captures.byId[key] ?? ({ at: 0, title: "", url: "", uuid: "", gone: true, video: false })
            readonly property bool mine: key in shots.marked
            readonly property size pixels: Accessible.focused || activeFocus ? shots.sizeOf(shot) : Qt.size(0, 0)
            width: grid.tile
            height: grid.cellHeight - NgLook.px(6)
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.role: Accessible.ListItem
            Accessible.name: [shot.title, NgHistory.spoken(shot.at), shots.pixels(pixels), shots.placeOf(shot)].filter(Boolean).join(", ")
            Accessible.description: shots.t("Enter opens it", "Invio la apre")
            Accessible.selected: grid.currentIndex === index
            onClicked: {
                grid.currentIndex = index;
                grid.forceActiveFocus(Qt.MouseFocusReason);
            }
            onDoubleClicked: shots.open(shot)
            Keys.onReturnPressed: event => event.isAutoRepeat || shots.open(shot)
            Keys.onEnterPressed: event => event.isAutoRepeat || shots.open(shot)
            // (of the button itself: inside its content it would keep the clicks from it)
            DragHandler {
                target: null
                onActiveChanged: {
                    if (active) {
                        NgClips.drag(face, small.shot.uuid, small.shot.url);
                    }
                }
            }
            contentItem: Item {
                NgPicture {
                    id: face
                    x: grid.ring
                    y: grid.ring
                    width: parent.width - 2 * grid.ring
                    height: Math.round(grid.tile * 0.64) - grid.ring
                    direct: !small.shot.video
                    video: small.shot.video
                    url: small.shot.gone ? "" : small.shot.url
                }
                Rectangle {
                    anchors.fill: face
                    radius: NgLook.px(11)
                    color: small.hovered && grid.currentIndex !== small.index ? NgLook.hover : "transparent"
                }
                // (beside the picture, on the glass: on a white one it could not be seen)
                Rectangle {
                    anchors.fill: face
                    anchors.margins: -grid.ring
                    radius: NgLook.px(11) + grid.ring
                    color: "transparent"
                    visible: grid.currentIndex === small.index
                    border.width: Math.max(2, NgLook.px(small.activeFocus ? 2.5 : 2))
                    border.color: NgLook.chosenEdge
                }
                NgLabel {
                    anchors {
                        top: face.bottom
                        topMargin: grid.ring + NgLook.px(1)
                        horizontalCenter: parent.horizontalCenter
                    }
                    width: Math.min(implicitWidth, parent.width)
                    small: true
                    font.features: ({ "tnum": 1 })
                    font.weight: small.mine ? Font.DemiBold : Font.Normal
                    color: small.mine ? NgLook.ink : NgLook.soft
                    text: {
                        const day = NgHistory.when(small.shot.at), clock = NgHistory.clock(small.shot.at);
                        return day === clock ? clock : day + ", " + clock;
                    }
                }
            }
        }
        T.ScrollBar.vertical: T.ScrollBar {
            id: bar
            parent: shots
            x: parent.width + NgLook.px(2)
            y: grid.y + NgLook.px(4)
            height: grid.height - NgLook.px(8)
            implicitWidth: NgLook.px(9)
            minimumSize: 0.08
            hoverEnabled: true
            visible: size < 1
            contentItem: Item {
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: NgLook.px(bar.hovered || bar.pressed ? 6 : 4)
                    height: parent.height
                    radius: width / 2
                    color: Qt.alpha(NgLook.ink, bar.hovered || bar.pressed ? 0.6 : 0.38)
                }
            }
        }
    }
    NgEdges {
        id: edges
        list: grid
        length: grid.contentHeight
    }
}
