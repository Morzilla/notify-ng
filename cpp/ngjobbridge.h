/*
    SPDX-FileCopyrightText: 2026 Morzilla
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

#pragma once

#include <QObject>
#include <QString>
#include <qqmlregistration.h>

// (names of our own: Plasma's applet, in the same process, has the same classes)
namespace NgNotify
{

// NG: the jobs minimised out of their popup, told on the session bus, so that a window that shows them (Dolphin NG's
// title bar) can, and can bring a popup back or pause and cancel its job.
//
// On org.kde.plasmashell, /org/kde/ng/Jobs, interface org.kde.ng.Jobs:
//   Jobs() -> s             the jobs as a JSON list (see Globals.qml for the keys)
//   Restore(s id)           show the popup of the job again
//   Minimize(s id)          hide it into the list ("": every job going on)
//   Suspend(s id), Resume(s id), Cancel(s id)
//   signal Changed(s json)  the list after a change (at most once a second while a job goes on)
// A window that shows them holds the name org.kde.ng.JobsShown (queued, every process of it): while it is held, the
// panel leaves the jobs of files to it.
class NgJobBridge : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.kde.ng.Jobs")
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit NgJobBridge(QObject *parent = nullptr);

    // from Globals.qml: the list now
    Q_INVOKABLE void setJobs(const QString &json);

public Q_SLOTS:
    Q_SCRIPTABLE QString Jobs() const;
    Q_SCRIPTABLE void Restore(const QString &id);
    Q_SCRIPTABLE void Minimize(const QString &id);
    Q_SCRIPTABLE void Suspend(const QString &id);
    Q_SCRIPTABLE void Resume(const QString &id);
    Q_SCRIPTABLE void Cancel(const QString &id);

Q_SIGNALS:
    Q_SCRIPTABLE void Changed(const QString &json);

    void restoreRequested(const QString &id);
    void minimizeRequested(const QString &id);
    void suspendRequested(const QString &id);
    void resumeRequested(const QString &id);
    void cancelRequested(const QString &id);

private:
    QString m_json = QStringLiteral("[]");
};

} // namespace NgNotify
