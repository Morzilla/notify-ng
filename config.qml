/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.plasma.configuration as PlasmaConfig
import plasma.applet.org.morzilla.ngnotify as Notifications

PlasmaConfig.ConfigModel {
    PlasmaConfig.ConfigCategory {
        name: Notifications.NgHistory.t("General", "Generale")
        icon: "preferences-desktop-notification-bell"
        source: "ConfigGeneral.qml"
    }
}
