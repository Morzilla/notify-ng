/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#include "ngjobbridge.h"

#include <QDBusConnection>

NgJobBridge::NgJobBridge(QObject *parent)
    : QObject(parent)
{
    // (one notifications widget per shell serves it: a second one finds the path taken, and only keeps its list)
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
