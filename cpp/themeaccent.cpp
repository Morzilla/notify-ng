/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "themeaccent.h"

#include <KConfigGroup>
#include <KSharedConfig>
#include <QDBusConnection>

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

qreal ThemeAccent::secondHue() const
{
    return m_secondHue;
}

bool ThemeAccent::full() const
{
    return m_full;
}

bool ThemeAccent::accentRight() const
{
    return m_accentRight;
}

void ThemeAccent::read()
{
    const auto config = KSharedConfig::openConfig(u"breezengrc"_s);
    config->reparseConfiguration();
    const KConfigGroup common = config->group(u"Common"_s);
    const QColor second(common.readEntry("AuroraSecondAccent", QString()));
    m_secondHue = second.isValid() ? second.hslHueF() : -1;
    m_full = common.readEntry("AuroraFullSelection", false);
    m_accentRight = common.readEntry("AuroraAccentRight", false);
    Q_EMIT changed();
}
}
