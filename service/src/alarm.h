// SPDX-FileCopyrightText: 2026 Morzilla
// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <QObject>

class QSocketNotifier;

// Rings at a moment of the clock on the wall: at once after a sleep in which it passed, and also when the clock is set to another
// time, as the moment may have come with it. It costs nothing meanwhile.
class Alarm : public QObject
{
    Q_OBJECT

public:
    explicit Alarm(QObject *parent = nullptr);
    ~Alarm() override;

    // milliseconds since 1970; 0: none
    void set(qint64 moment);
    bool isSet() const;

Q_SIGNALS:
    void rang();

private:
    int m_timer = -1;
    qint64 m_moment = 0;
};
