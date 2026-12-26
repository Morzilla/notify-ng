/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// One thing of the timeline: its time, its node on the rail with the sign of its kind, and what it says: a line, or with everything
// in it when it is open. What stands on the rail before it (a day, an hour, a long silence) is a part of it: no mark is there without an entry.

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import plasma.applet.org.morzilla.ngnotify

Item {
    id: row

    // made by NgColumn (see its show... functions, and place)
    required property var entry
    required property Item page
    property bool opened: false
    // pinned: it stands over the timeline, and not on the rail
    property bool fixed: false
    readonly property bool later: !!entry.later
    readonly property color tint: NgLook.kindColor(entry.category ?? "")
    // the pointer or the keyboard is at it, or its menu is open
    readonly property bool hot: over.hovered && !page.menuOpen || (page.byKeys && page.holds(row)) || (page.menuKey.length > 0 && page.menuKey === entry.key)
    // no line of it is cut
    property bool whole: false
    // (a title that is cut only by the commands beside it is whole without them)
    readonly property bool long: opened && (!!inside.item?.cut || (title.truncated && !title.fits) || whole)
    // the picture beside the words: a file that is no picture, or who writes
    readonly property bool small: opened && !!entry.picture && !entry.large
    readonly property bool faced: opened && !!entry.face
    readonly property alias button: button
    // what is on the rail before it: { section, hour, gap }, nothing where the page says it already
    readonly property var mark: entry.mark ?? ({})
    readonly property bool typing: !!inside.item?.typing
    // he is at it: it must not move under him
    readonly property bool held: over.hovered || typing || button.visualFocus || (page.menuKey.length > 0 && page.menuKey === entry.key)

    readonly property real node: page.railNode
    readonly property real middle: page.railAt
    readonly property color railColor: Qt.alpha(NgLook.accent, NgLook.dark ? 0.34 : 0.42)
    readonly property real lead: page.crisp(sign.visible ? sign.height : entry.air ?? 0)

    implicitHeight: lead + button.height + (fixed ? 0 : NgLook.px(opened ? 8 : 3))

    HoverHandler {
        id: over
    }

    component Rail: Rectangle {
        x: row.middle - width / 2
        width: row.page.railWidth
        color: row.railColor
    }

    // (a rail that is only dots: nothing happened for long, or what is to come)
    component Dots: Repeater {
        id: dots
        property real from: 0
        property real to: 0
        property bool wanted: false
        readonly property real step: row.page.railWidth
        model: wanted ? Math.max(0, Math.floor((to - from) / (3 * step))) : 0
        delegate: Rail {
            required property int index
            y: dots.from + index * 3 * height
            height: width
            color: Qt.alpha(NgLook.accent, NgLook.dark ? 0.6 : 0.7)
        }
    }

    // --- before it

    Rail {
        id: upper
        // (the rail begins with the first day, or with the first node)
        readonly property real dotAt: row.page.crisp(word.y + (word.height - row.page.railDot) / 2)
        visible: !row.fixed && !row.mark.gap && (!row.entry.first || !!row.mark.section)
        color: row.later ? "transparent" : row.railColor
        y: row.entry.first ? dotAt : 0
        height: button.y + bead.y - NgLook.px(2) - y
        // (a day has its own dot on the rail)
        Rectangle {
            visible: !!row.mark.section
            x: (parent.width - width) / 2
            y: parent.dotAt - parent.y
            width: row.page.railDot
            height: width
            radius: width / 2
            color: NgLook.accent
        }
        Rectangle {
            visible: !!row.mark.hour
            x: (parent.width - width) / 2
            y: row.page.crisp(word.y + word.height / 2)
            width: row.page.railDot
            height: row.page.railWidth
            color: NgLook.accent
        }
    }
    // (nothing happened for long: the rail is broken)
    Dots {
        wanted: !!row.mark.gap && !row.entry.first
        to: button.y + bead.y - NgLook.px(2)
    }
    Dots {
        wanted: row.later && upper.visible
        from: upper.y + (row.mark.section ? row.page.railDot : 0)
        to: button.y + bead.y - NgLook.px(2)
    }
    Dots {
        wanted: row.later && !row.entry.last
        from: disc.y + disc.height + NgLook.px(2)
        to: row.height
    }
    Item {
        id: sign
        visible: !!(row.mark.section || row.mark.hour || row.mark.gap)
        x: button.x
        width: button.width
        height: NgLook.px(row.mark.section ? 38 : row.mark.gap ? 26 + Math.min(16, 5 * Math.log2(row.mark.hours / 3)) : 24)
        NgLabel {
            id: word
            x: NgLook.px(row.mark.section ? 0 : 12)
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: NgLook.px(row.mark.section ? 2 : 0)
            width: Math.min(implicitWidth, parent.width - x)
            small: !row.mark.section
            text: row.mark.section || row.mark.gap || row.mark.hour || ""
            font.weight: row.mark.section ? Font.DemiBold : Font.Normal
            Accessible.role: row.mark.section ? Accessible.Heading : Accessible.StaticText
            Accessible.name: text
        }
        // (a day that begins after a silence says both)
        NgLabel {
            anchors.verticalCenter: word.verticalCenter
            x: word.width + NgLook.px(10)
            width: parent.width - x
            small: true
            visible: !!row.mark.section && text.length > 0
            text: row.mark.since ?? ""
        }
        Rectangle {
            visible: !!row.mark.hour
            anchors {
                left: word.right
                right: parent.right
                leftMargin: NgLook.px(8)
                rightMargin: NgLook.px(12)
            }
            y: row.page.crisp(word.y + word.height / 2)
            height: 1
            color: NgLook.line
        }
    }

    // --- its time and its node

    NgLabel {
        width: row.page.railTimes
        y: bead.y + button.y + (bead.height - height) / 2
        horizontalAlignment: Text.AlignRight
        small: true
        visible: !row.fixed
        color: row.entry.fresh ? NgLook.ink : NgLook.soft
        font.features: ({ "tnum": 1 })
        text: row.entry.hour ?? ""
        // (said with the entry)
        Accessible.ignored: true
    }
    Rectangle {
        id: disc
        visible: !row.fixed
        x: row.middle - width / 2
        y: button.y + bead.y
        width: row.node
        height: width
        radius: width / 2
        color: row.entry.fresh ? Qt.alpha(row.tint, NgLook.dark ? 0.26 : 0.2) : NgLook.control
        border.width: row.entry.wrong || row.entry.fresh ? Math.max(1, NgLook.px(1.5)) : 1
        border.color: row.entry.wrong ? NgLook.amber : row.entry.fresh ? row.tint : NgLook.rim
        Kirigami.Icon {
            anchors.centerIn: parent
            anchors.alignWhenCentered: false
            width: row.page.railGlyph
            height: width
            source: NgHistory.sign(row.later ? "sign-later" : row.entry.category ? "kind-" + row.entry.category : "")
            isMask: true
            color: row.tint
            roundToIconSize: false
        }
    }
    Rail {
        visible: !row.entry.last && !row.later && !row.fixed
        y: disc.y + disc.height + NgLook.px(2)
        height: row.height - y
    }

    // --- what it says

    T.AbstractButton {
        id: button

        readonly property var entry: row.entry
        readonly property bool typing: row.typing

        x: row.fixed ? 0 : row.page.railEnd
        y: row.lead
        width: row.width - x
        implicitHeight: row.page.crisp(layout.implicitHeight + 2 * layout.y)
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Accessible.role: Accessible.ListItem
        Accessible.name: [row.fixed ? NgHistory.t("Pinned", "Fissata") : row.later ? NgHistory.t("Comes back %1 at %2", "Torna %1 alle %2").arg(row.entry.day).arg(row.entry.hour) : "", row.entry.fresh ? NgHistory.t("New", "Nuova") : "", row.entry.solved ? NgHistory.t("Solved", "Risolto") : row.entry.wrong ? NgHistory.t("Error", "Errore") : "", row.entry.title, row.entry.sub,
            (row.entry.count ?? 1) > 1 ? times.text : "", NgHistory.spoken(row.entry.at ?? 0), row.page.kindName(row.entry.category ?? "")].filter(Boolean).join(", ")
        Accessible.description: row.entry.capture ? NgHistory.t("Enter shows the captures", "Invio mostra le catture") : row.opened ? NgHistory.t("Open", "Aperta") : NgHistory.t("Closed", "Chiusa")
        onClicked: row.entry.capture ? row.page.browse(row) : row.page.toggle(row)
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        Keys.onPressed: event => {
            if (!row.typing) {
                row.page.pressed(event, row.entry, button);
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: point => row.page.menuFor(row.entry, button, point.position)
        }

        // (the place of the node, beside the first line)
        Item {
            id: bead
            y: NgLook.px(17) - height / 2
            height: row.node
        }

        background: Rectangle {
            radius: NgLook.px(row.opened ? 16 : 14)
            border.width: button.visualFocus ? Math.max(1, NgLook.px(1.5)) : row.opened || row.fixed || row.hot ? 1 : 0
            border.color: button.visualFocus ? NgLook.chosenEdge : row.opened && row.hot ? Qt.alpha(NgLook.accent, 0.6) : NgLook.rim
            color: row.hot ? NgLook.hover : "transparent"
            gradient: row.opened || row.fixed ? tray : null
            Gradient {
                id: tray
                GradientStop {
                    position: 0
                    color: NgLook.trayTop
                }
                GradientStop {
                    position: 1
                    color: NgLook.trayFoot
                }
            }
        }
        contentItem: Item {
            ColumnLayout {
                id: layout
                x: NgLook.px(row.fixed ? 15 : 12)
                y: NgLook.px(row.fixed && !row.opened ? 13 : 7)
                width: parent.width - x - NgLook.px(6)
                spacing: NgLook.px(6)

                RowLayout {
                    id: heading
                    spacing: NgLook.px(8)
                    Item {
                        implicitWidth: NgLook.px(18)
                        implicitHeight: NgLook.px(20)
                        Layout.alignment: Qt.AlignTop
                        Rectangle {
                            anchors.centerIn: parent
                            width: NgLook.px(18)
                            height: width
                            visible: !!row.entry.solved
                            radius: width / 2
                            color: "transparent"
                            border.width: Math.max(1, NgLook.px(1.3))
                            border.color: NgLook.soft
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: NgLook.px(row.entry.solved ? 11 : 17)
                            height: width
                            fallback: "preferences-desktop-notification-symbolic"
                            source: row.entry.solved ? "checkmark-symbolic" : row.entry.wrong ? "dialog-error-symbolic" : row.entry.symbol || row.entry.icon || "preferences-desktop-notification-symbolic"
                            // (a grey icon of a theme can be too near to the glass)
                            isMask: !!row.entry.solved || !!row.entry.wrong || !!row.entry.symbol || NgHistory.isPlain(String(source))
                            color: row.entry.wrong ? NgLook.amber : NgLook.soft
                            roundToIconSize: false
                        }
                    }
                    NgLabel {
                        id: title
                        // it is one line, without the commands beside it: it stays one with them, and nothing moves under the pointer
                        readonly property bool fits: Math.ceil(implicitWidth) <= heading.width - NgLook.px(18) - 2 * heading.spacing - tail.own
                        Layout.fillWidth: true
                        Layout.maximumWidth: row.opened ? Infinity : Math.ceil(implicitWidth)
                        Layout.minimumHeight: NgLook.px(20)
                        textFormat: row.page.sift.words ? Text.StyledText : Text.PlainText
                        text: row.page.sift.words ? row.page.sift.lit(row.entry.title) : row.entry.title
                        font.weight: row.opened || row.fixed || row.entry.fresh ? Font.DemiBold : Font.Normal
                        wrapMode: row.opened && !fits ? Text.Wrap : Text.NoWrap
                        maximumLineCount: !row.opened ? 1 : row.whole ? 20 : 3
                    }
                    // (closed, the first words of the rest)
                    NgLabel {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        visible: !row.opened
                        small: true
                        textFormat: row.page.sift.words ? Text.StyledText : Text.PlainText
                        readonly property string brief: (row.entry.sub ?? "").slice(0, 120).replace(/\s+/g, " ")
                        text: row.page.sift.words ? row.page.sift.lit(brief) : brief
                    }
                    // What is at the end of the line: how many times it was told, or when it comes back; with the pointer on it, what
                    // can be done. (Beside a longer title the place is always there: nothing wraps anew)
                    Item {
                        id: tail
                        Layout.alignment: Qt.AlignTop
                        readonly property real own: more.visible ? more.implicitWidth : 0
                        implicitWidth: Math.max(own, (row.opened && !title.fits) || row.hot ? 3 * NgLook.px(28) : 0)
                        implicitHeight: NgLook.px(20)
                        Row {
                            id: more
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !row.hot
                            spacing: NgLook.px(8)
                            rightPadding: NgLook.px(4)
                            Rectangle {
                                visible: (row.entry.count ?? 1) > 1
                                anchors.verticalCenter: parent.verticalCenter
                                implicitWidth: times.implicitWidth + NgLook.px(14)
                                implicitHeight: NgLook.px(20)
                                radius: height / 2
                                color: NgLook.control
                                NgLabel {
                                    id: times
                                    anchors.centerIn: parent
                                    small: true
                                    text: NgHistory.t("%1 times", "%1 volte").arg(row.entry.count ?? 1)
                                }
                            }
                            NgLabel {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: row.later || (row.fixed && row.opened)
                                small: true
                                text: row.later ? row.entry.day ?? "" : row.entry.time ?? ""
                            }
                            Kirigami.Icon {
                                visible: row.fixed
                                anchors.verticalCenter: parent.verticalCenter
                                width: NgLook.px(16)
                                height: width
                                source: NgHistory.sign("sign-pin")
                                isMask: true
                                color: NgLook.accent
                                roundToIconSize: false
                            }
                        }
                        Loader {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            active: row.hot
                            sourceComponent: NgActs {
                                owner: row
                            }
                        }
                    }
                }
                // Everything in it. (Most entries are a line, and there can be hundreds: it is made when it opens)
                Loader {
                    id: inside
                    active: row.opened
                    visible: active
                    Layout.fillWidth: true
                    sourceComponent: ColumnLayout {
                        readonly property bool cut: words.truncated
                        readonly property bool typing: (answer.item as NgReply)?.typing ?? false
                        spacing: layout.spacing
                        RowLayout {
                            id: pictures
                            visible: row.opened && !!row.entry.picture && !!row.entry.large
                            Layout.fillWidth: true
                            Layout.rightMargin: NgLook.px(6)
                            spacing: NgLook.px(6)
                            // the captures told with this one
                            readonly property var others: row.opened ? (row.entry.shots ?? []).slice(1) : []
                            NgPicture {
                                id: sight
                                url: pictures.visible ? row.entry.picture : ""
                                direct: !!row.entry.direct
                                video: !!row.entry.video
                                Layout.fillWidth: true
                                Layout.preferredHeight: NgLook.px(96)
                                NgPull {
                                    owner: row
                                    url: sight.url
                                    uuid: row.entry.shots?.[0]?.uuid ?? ""
                                    onClicked: button.click()
                                }
                            }
                            Column {
                                visible: pictures.others.length > 0
                                spacing: pictures.spacing
                                Repeater {
                                    model: Math.min(2, pictures.others.length)
                                    delegate: NgPicture {
                                        id: other
                                        required property int index
                                        readonly property int more: index === 1 ? pictures.others.length - 2 : 0
                                        width: NgLook.px(72)
                                        height: pictures.others.length > 1 ? (NgLook.px(96) - pictures.spacing) / 2 : NgLook.px(96)
                                        direct: !!pictures.others[index]?.uuid
                                        url: pictures.others[index]?.url ?? ""
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: other.more > 0
                                            radius: NgLook.px(11)
                                            color: Qt.rgba(0.04, 0.06, 0.12, 0.66)
                                            NgLabel {
                                                anchors.centerIn: parent
                                                color: "white"
                                                font.weight: Font.DemiBold
                                                text: "+" + other.more
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        RowLayout {
                            visible: words.text.length > 0 || row.small || row.faced || row.long
                            Layout.rightMargin: NgLook.px(6)
                            spacing: NgLook.px(10)
                            NgPicture {
                                id: paper
                                visible: row.small
                                url: visible ? row.entry.picture : ""
                                Layout.preferredWidth: NgLook.px(48)
                                Layout.preferredHeight: NgLook.px(40)
                                NgPull {
                                    owner: row
                                    url: paper.url
                                    onClicked: button.click()
                                }
                            }
                            NgFace {
                                id: person
                                visible: row.faced
                                Layout.alignment: Qt.AlignTop
                                entry: row.entry
                                size: 32
                            }
                            ColumnLayout {
                                spacing: 0
                                NgLabel {
                                    id: words
                                    Layout.fillWidth: true
                                    small: !row.entry.message
                                    visible: text.length > 0
                                    readonly property string said: row.opened ? row.entry.sub ?? "" : ""
                                    textFormat: row.page.sift.words ? Text.StyledText : Text.PlainText
                                    text: row.page.sift.words ? row.page.sift.lit(said) : said
                                    wrapMode: Text.Wrap
                                    maximumLineCount: row.whole ? 60 : 8
                                }
                                NgButton {
                                    visible: row.long
                                    bare: true
                                    Layout.leftMargin: -NgLook.px(8)
                                    text: row.whole ? NgHistory.t("Less", "Meno") : NgHistory.t("The whole text", "Tutto il testo")
                                    onClicked: {
                                        row.page.keepStill(row);
                                        row.whole = !row.whole;
                                    }
                                }
                            }
                        }
                        Flow {
                            id: below
                            Layout.fillWidth: true
                            visible: row.opened && deeds.count > 0
                            spacing: NgLook.px(8)
                            Repeater {
                                id: deeds
                                model: row.opened ? (row.entry.buttons ?? []).length : 0
                                delegate: NgAction {
                                    owner: row
                                    most: below.width
                                }
                            }
                        }
                        Loader {
                            id: answer
                            active: row.opened && !!row.entry.reply
                            visible: active
                            Layout.fillWidth: true
                            Layout.rightMargin: NgLook.px(6)
                            sourceComponent: NgReply {
                                owner: row
                            }
                        }
                        // (the last line needs a little more air below than a line that is alone)
                        Item {
                            implicitHeight: NgLook.px(1)
                        }
                    }
                }
            }
        }
    }
}
