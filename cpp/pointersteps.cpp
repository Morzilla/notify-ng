/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "pointersteps.h"

#include <QGuiApplication>
#include <QtWaylandClient/QWaylandClientExtension>

#include "qwayland-relative-pointer-unstable-v1.h"

namespace NgNotify
{

class RelativeManager : public QWaylandClientExtensionTemplate<RelativeManager>, public QtWayland::zwp_relative_pointer_manager_v1
{
public:
    RelativeManager()
        : QWaylandClientExtensionTemplate<RelativeManager>(1)
    {
        initialize();
    }
    ~RelativeManager() override
    {
        if (isActive() && qGuiApp) {
            destroy();
        }
    }
};

class RelativePointer : public QtWayland::zwp_relative_pointer_v1
{
public:
    RelativePointer(::zwp_relative_pointer_v1 *pointer, PointerSteps *steps)
        : QtWayland::zwp_relative_pointer_v1(pointer)
        , m_steps(steps)
    {
    }
    ~RelativePointer() override
    {
        if (qGuiApp) {
            destroy();
        }
    }

protected:
    void zwp_relative_pointer_v1_relative_motion(uint32_t, uint32_t, wl_fixed_t dx, wl_fixed_t, wl_fixed_t, wl_fixed_t) override
    {
        Q_EMIT m_steps->stepped(wl_fixed_to_double(dx));
    }

private:
    PointerSteps *m_steps;
};

PointerSteps::PointerSteps(QObject *parent)
    : QObject(parent)
{
}

PointerSteps::~PointerSteps() = default;

void PointerSteps::setActive(bool active)
{
    if (active == m_active) {
        return;
    }
    m_active = active;
    m_pointer.reset();
    if (active) {
        if (!m_manager) {
            m_manager = std::make_unique<RelativeManager>();
        }
        const auto *wayland = qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>();
        if (wayland && wayland->pointer() && m_manager->isActive()) {
            m_pointer = std::make_unique<RelativePointer>(m_manager->get_relative_pointer(wayland->pointer()), this);
        }
    }
    Q_EMIT activeChanged();
}

} // namespace NgNotify

#include "moc_pointersteps.cpp"
