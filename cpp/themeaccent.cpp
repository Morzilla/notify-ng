/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "themeaccent.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <QDBusConnection>

#include <algorithm>

using namespace Qt::StringLiterals;

namespace NgNotify
{
ThemeAccent::ThemeAccent(QObject *parent)
    : QObject(parent)
{
    // (its settings page says so to every program with this signal, a moment before the file is sure to be written)
    m_later.setSingleShot(true);
    m_later.setInterval(150);
    connect(&m_later, &QTimer::timeout, this, &ThemeAccent::read);
    QDBusConnection::sessionBus().connect(QString(), u"/BreezeStyle"_s, u"org.kde.Breeze.Style"_s, u"reparseConfiguration"_s, &m_later, SLOT(start()));
    read();
}

void ThemeAccent::read()
{
    const auto config = KSharedConfig::openConfig(u"breezengrc"_s);
    config->reparseConfiguration();
    const KConfigGroup common = config->group(u"Common"_s);
    const auto within = [&common](const char *key, int normal, int least, int most) {
        return std::clamp(common.readEntry(key, normal), least, most);
    };
    const QColor second(common.readEntry("AuroraSecondAccent", QString()));
    m_second = second.isValid() ? second : QColor(Qt::transparent);
    m_accentRight = common.readEntry("AuroraAccentRight", false);
    m_full = common.readEntry("AuroraFullSelection", false);
    m_tinted = common.readEntry("AccentTint", true);
    m_body = within("AuroraBodyOpacity", -1, -1, 100);
    m_side = within("AuroraSidebarOpacity", -1, -1, 100);
    m_panelVeil = within("AuroraPanelVeil", 5, 0, 40);
    m_buttonVeil = within("AuroraButtonVeil", 7, 0, 40);
    m_menuAccent = within("AuroraMenuAccent", 20, 0, 60);
    m_grain = within("AuroraGrain", 30, 0, 100);
    m_thickness = within("AuroraThickness", 0, 0, 100);
    m_lights = within("AuroraLights", 100, 0, 180) / 100.0;
    const bool corners = common.readEntry("AuroraCornerLights", true);
    m_firstLight = corners ? within("AuroraAccentStrength", 100, 0, 200) / 100.0 : 0;
    m_secondLight = corners ? within("AuroraSecondStrength", 100, 0, 200) / 100.0 : 0;
    m_flush = common.readEntry("SidebarFlush", false);
    const QString relief = common.readEntry("PanelLook", QString());
    m_relief = relief == "raised"_L1 ? 1 : relief == "tinted"_L1 ? 2 : 0;
    const QString halo = common.readEntry("TextShadow", QString());
    m_halo = halo == "Never"_L1 ? 0 : halo == "Always"_L1 ? 2 : 1;
    // (100, its default, is "as the look has it")
    const int menu = config->group(u"Style"_s).readEntry("MenuOpacity", 100);
    m_menu = menu >= 100 ? 75 : std::max(0, menu);

    // (the look is in the name of the window decoration's theme; under another decoration, in the settings)
    const auto windows = KSharedConfig::openConfig(u"kwinrc"_s);
    windows->reparseConfiguration();
    const QString theme = windows->group(u"org.kde.kdecoration2"_s).readEntry("theme", QString());
    m_airy = theme.startsWith("Breeze NG Aurora"_L1, Qt::CaseInsensitive) ? theme.endsWith("Light"_L1, Qt::CaseInsensitive)
                                                                           : common.readEntry("AuroraAiry", false);
    Q_EMIT changed();
}
}
