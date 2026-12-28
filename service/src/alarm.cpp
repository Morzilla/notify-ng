// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#include "alarm.h"

#include <QSocketNotifier>

#include <cerrno>
#include <cstring>
#include <sys/timerfd.h>
#include <unistd.h>

Alarm::Alarm(QObject *parent)
    : QObject(parent)
    , m_timer(timerfd_create(CLOCK_REALTIME, TFD_NONBLOCK | TFD_CLOEXEC))
{
    if (m_timer < 0) {
        qWarning("ng-notifyd: no timer, what is put off comes back only when the list is looked at: %s", strerror(errno));
        return;
    }
    auto *notifier = new QSocketNotifier(m_timer, QSocketNotifier::Read, this);
    connect(notifier, &QSocketNotifier::activated, this, [this] {
        quint64 times;
        // (an error is an answer: the clock was set. Then the timer is to be set again)
        if (read(m_timer, &times, sizeof(times)) < 0 && errno == EAGAIN) {
            return;
        }
        m_moment = 0;
        Q_EMIT rang();
    });
}

Alarm::~Alarm()
{
    if (m_timer >= 0) {
        close(m_timer);
    }
}

void Alarm::set(qint64 moment)
{
    m_moment = moment;
    if (m_timer < 0) {
        return;
    }
    itimerspec when{};
    when.it_value.tv_sec = moment / 1000;
    when.it_value.tv_nsec = (moment % 1000) * 1000000;
    timerfd_settime(m_timer, TFD_TIMER_ABSTIME | TFD_TIMER_CANCEL_ON_SET, &when, nullptr);
}

bool Alarm::isSet() const
{
    return m_moment > 0;
}
