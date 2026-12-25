/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "ngjobbridge.h"

#include <QDBusConnection>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

NgJobBridge::NgJobBridge(QObject *parent)
    : QObject(parent)
{
    // (one object per shell serves it. The tray's applet, patched as it was before this one, may have been there first: it is
    // stopped now, and its object has nothing more to say)
    QDBusConnection::sessionBus().unregisterObject(QStringLiteral("/org/kde/ng/Jobs"));
    QDBusConnection::sessionBus().registerObject(QStringLiteral("/org/kde/ng/Jobs"),
                                                 this,
                                                 QDBusConnection::ExportScriptableSlots | QDBusConnection::ExportScriptableSignals);
}

void NgJobBridge::setJobs(const QString &json)
{
    if (json == m_json) {
        return;
    }
    m_json = json;
    Q_EMIT Changed(m_json);
}

QString NgJobBridge::Jobs() const
{
    return m_json;
}

void NgJobBridge::Restore(const QString &id)
{
    Q_EMIT restoreRequested(id);
}

void NgJobBridge::Minimize(const QString &id)
{
    Q_EMIT minimizeRequested(id);
}

void NgJobBridge::Suspend(const QString &id)
{
    Q_EMIT suspendRequested(id);
}

void NgJobBridge::Resume(const QString &id)
{
    Q_EMIT resumeRequested(id);
}

void NgJobBridge::Cancel(const QString &id)
{
    Q_EMIT cancelRequested(id);
}

} // namespace NgNotify
