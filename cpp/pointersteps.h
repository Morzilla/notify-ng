/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QObject>
#include <qqmlregistration.h>

#include <memory>

namespace NgNotify
{

class RelativeManager;
class RelativePointer;

// How far the pointer goes, step by step, whatever happens to the window it is in. Its place is told from the window's
// corner: of no use while that corner moves with it.
class PointerSteps : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active MEMBER m_active WRITE setActive NOTIFY activeChanged)

public:
    explicit PointerSteps(QObject *parent = nullptr);
    ~PointerSteps() override;

    void setActive(bool active);

Q_SIGNALS:
    void activeChanged();
    void stepped(qreal dx);

private:
    std::unique_ptr<RelativeManager> m_manager;
    std::unique_ptr<RelativePointer> m_pointer;
    bool m_active = false;
};

} // namespace NgNotify
