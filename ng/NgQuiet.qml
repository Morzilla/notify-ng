/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// "Do not disturb", at the foot: on or off, until when, and what came meanwhile.

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.extras as PlasmaExtras
import plasma.applet.org.morzilla.ngnotify

RowLayout {
    id: quiet

    required property NotificationManager.Settings settings
    property int silent: 0
    readonly property bool on: Globals.inhibited
    readonly property real until: settings.notificationsInhibitedUntil.getTime()
    readonly property bool ends: !isNaN(until) && until > Date.now() && until - Date.now() < 100 * 86400000

    spacing: NgLook.px(8)

    function hush(date: date) {
        settings.notificationsInhibitedUntil = date;
        settings.save();
    }
    function inHours(hours: int): date {
        const d = new Date();
        d.setHours(d.getHours() + hours, d.getMinutes(), 0, 0);
        return d;
    }
    function tomorrow(): date {
        const d = new Date();
        d.setDate(d.getDate() + (d.getHours() < 6 ? 0 : 1));
        d.setHours(6, 0, 0, 0);
        return d;
    }
    function evening(): date {
        const d = new Date();
        d.setHours(20, 0, 0, 0);
        return d;
    }
    function always(): date {
        const d = new Date();
        d.setFullYear(d.getFullYear() + 1);
        return d;
    }
    // why it is on, when it is not him who chose it
    function because(): string {
        if (settings.notificationsInhibitedByApplication && settings.notificationInhibitionApplications.length > 0) {
            return NgHistory.t("while %1 is active", "finché è attivo %1").arg(settings.notificationInhibitionApplications[0]);
        }
        if (settings.inhibitNotificationsWhenScreensMirrored && settings.screensMirrored) {
            return NgHistory.t("screens are mirrored", "gli schermi sono duplicati");
        }
        if (settings.inhibitNotificationsWhenFullscreen && settings.fullscreenFocused) {
            return NgHistory.t("a full screen window", "una finestra a schermo intero");
        }
        return "";
    }

    Kirigami.Icon {
        implicitWidth: NgLook.px(18)
        implicitHeight: NgLook.px(18)
        source: "notifications-disabled-symbolic"
        isMask: true
        color: quiet.on ? NgLook.accent : NgLook.ink
        roundToIconSize: false
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        NgLabel {
            id: title
            Layout.fillWidth: true
            text: NgHistory.t("Do not disturb", "Non disturbare")
            font.weight: Font.DemiBold
        }
        NgLabel {
            Layout.fillWidth: true
            small: true
            text: !quiet.on ? NgHistory.t("off", "spento")
                : [quiet.because() || (quiet.silent > 0 ? "" : NgHistory.t("on", "acceso")), quiet.silent > 0 ? NgHistory.t("%1 kept silent", "%1 in silenzio").arg(quiet.silent) : ""].filter(Boolean).join(", ")
        }
    }
    NgButton {
        id: hour
        // (with large letters it is the first to go: it is in the menu too)
        visible: !quiet.on && quiet.width >= NgLook.px(18) + title.implicitWidth + implicitWidth + choose.implicitWidth + toggle.implicitWidth + 4 * quiet.spacing
        text: NgHistory.t("1 hour", "1 ora")
        onClicked: quiet.hush(quiet.inHours(1))
    }
    NgButton {
        id: choose
        text: !quiet.on ? NgHistory.t("Until", "Fino a") : quiet.ends ? NgHistory.t("Until %1", "Fino alle %1").arg(NgHistory.when(quiet.until)) : NgHistory.t("Until I turn it off", "Finché non lo spengo")
        tail: "arrow-down-symbolic"
        visible: !quiet.on || quiet.because().length === 0
        onClicked: menu.open(0, height)

        PlasmaExtras.ModelContextMenu {
            id: menu
            visualParent: choose
            model: [
                { text: NgHistory.t("For 1 hour", "Per 1 ora"), what: "1" },
                { text: NgHistory.t("For 4 hours", "Per 4 ore"), what: "4" },
                { text: NgHistory.t("Until this evening (20:00)", "Fino a stasera (20:00)"), what: "evening" },
                { text: NgHistory.t("Until tomorrow morning (6:00)", "Fino a domattina (6:00)"), what: "tomorrow" },
                { text: NgHistory.t("Until I turn it off", "Finché non lo spengo"), what: "always" }
            ].filter(one => one.what !== "evening" || new Date().getHours() < 20)
            onClicked: model => quiet.hush(model.what === "evening" ? quiet.evening() : model.what === "tomorrow" ? quiet.tomorrow() : model.what === "always" ? quiet.always() : quiet.inHours(Number(model.what)))
        }
    }
    NgSwitch {
        id: toggle
        text: NgHistory.t("Do not disturb", "Non disturbare")
        checked: quiet.on
        onToggled: {
            if (checked) {
                quiet.hush(quiet.always());
            } else {
                Globals.revokeInhibitions();
            }
            checked = Qt.binding(() => quiet.on);
        }
    }
}
