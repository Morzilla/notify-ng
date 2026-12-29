/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "columnwindow.h"

#include <QGuiApplication>
#include <QQuickItem>
#include <QScreen>

#include <KWindowEffects>

#include <LayerShellQt/Window>

#include <utility>

using Layer = LayerShellQt::Window;

namespace NgNotify
{

ColumnWindow::ColumnWindow()
    : m_layer(Layer::get(this))
{
    m_layer->setLayer(Layer::LayerTop);
    m_layer->setScope(QStringLiteral("ng-notify"));
    m_layer->setKeyboardInteractivity(Layer::KeyboardInteractivityOnDemand);
    m_layer->setCloseOnDismissed(true);
    // (a floating panel comes down to its edge and goes up again a step at a time: the column follows once)
    m_settle.setSingleShot(true);
    m_settle.setInterval(150);
    connect(&m_settle, &QTimer::timeout, this, &ColumnWindow::place);
    connect(qApp, &QGuiApplication::focusWindowChanged, this, [this](const QWindow *window) {
        if (std::exchange(m_waits, false) && m_shown && !m_reserves && window != this) {
            Q_EMIT left();
        }
    });
}

ColumnWindow::~ColumnWindow() = default;

QWindow *ColumnWindow::panel() const
{
    return m_panel;
}

void ColumnWindow::setPanel(QWindow *panel)
{
    if (panel == m_panel) {
        return;
    }
    if (m_panel) {
        disconnect(m_panel, nullptr, this, nullptr);
        disconnect(m_panel, nullptr, &m_settle, nullptr);
        if (m_panelItem) {
            disconnect(m_panelItem, nullptr, &m_settle, nullptr);
        }
    }
    m_panel = panel;
    if (panel) {
        const auto settle = qOverload<>(&QTimer::start);
        connect(panel, &QWindow::widthChanged, &m_settle, settle);
        connect(panel, &QWindow::heightChanged, &m_settle, settle);
        connect(panel, &QWindow::screenChanged, this, &ColumnWindow::remap);
        connect(panel, &QWindow::visibleChanged, this, &ColumnWindow::lookAtPanel);
        connect(panel, &QObject::destroyed, this, &ColumnWindow::lookAtPanel);
        if (panel->inherits("PanelView")) {
            connect(panel, SIGNAL(visibilityModeChanged()), &m_settle, SLOT(start()));
        }
        if (auto *layer = panelLayer()) {
            connect(layer, &Layer::exclusionZoneChanged, &m_settle, settle);
        }
        const auto items = qobject_cast<QQuickWindow *>(panel) ? static_cast<QQuickWindow *>(panel)->contentItem()->childItems() : QList<QQuickItem *>();
        for (QQuickItem *item : items) {
            if (item->metaObject()->indexOfSignal("panelMaskChanged()") >= 0) {
                m_panelItem = item;
                connect(item, SIGNAL(panelMaskChanged()), &m_settle, SLOT(start()));
                if (item->metaObject()->indexOfSignal("touchingWindowChanged()") >= 0) {
                    connect(item, SIGNAL(touchingWindowChanged()), &m_settle, SLOT(start()));
                }
            }
        }
    }
    Q_EMIT panelChanged();
    lookAtPanel();
    m_settle.start();
}

void ColumnWindow::setLocation(Plasma::Types::Location location)
{
    if (location != m_location) {
        m_location = location;
        Q_EMIT locationChanged();
        remap();
    }
}

void ColumnWindow::setBreadth(int breadth)
{
    if (breadth != m_breadth) {
        m_breadth = breadth;
        Q_EMIT breadthChanged();
        place();
    }
}

void ColumnWindow::setReserves(bool reserves)
{
    if (reserves != m_reserves) {
        m_reserves = reserves;
        // (changed in the settings, where the keyboard is: it goes when he goes on elsewhere)
        m_waits = !reserves && m_shown && !isActive();
        Q_EMIT reservesChanged();
        place();
    }
}

void ColumnWindow::setPulled(bool pulled)
{
    if (pulled != m_pulled) {
        m_pulled = pulled;
        Q_EMIT pulledChanged();
        place();
    }
}

bool ColumnWindow::onLeft() const
{
    return m_location == Plasma::Types::RightEdge;
}

// (asked of a window of another kind, it would make it one of the layer shell)
Layer *ColumnWindow::panelLayer() const
{
    return m_panel && m_panel->inherits("PanelView") ? Layer::get(m_panel) : nullptr;
}

void ColumnWindow::lookAtPanel()
{
    const bool there = m_panel && m_panel->isVisible();
    if (there != m_panelThere) {
        m_panelThere = there;
        Q_EMIT panelThereChanged();
    }
}

bool ColumnWindow::panelThere() const
{
    return m_panelThere;
}

qreal ColumnWindow::ratio() const
{
    return devicePixelRatio();
}

// It is away until the pointer calls it: always (1), or as long as a window is where it would be (2). See PanelView::VisibilityMode
bool ColumnWindow::panelHides() const
{
    const int mode = m_panel->property("visibilityMode").toInt();
    return mode == 1 || (mode == 2 && m_panelItem && m_panelItem->property("touchingWindow").toBool());
}

// How much of the screen the panel covers from its edge: a floating one more than it reserves
int ColumnWindow::panelExtent() const
{
    const bool bottom = m_location == Plasma::Types::BottomEdge;
    if (!panelLayer() || (!bottom && m_location != Plasma::Types::TopEdge) || panelHides()) {
        return 0;
    }
    const QRect whole(QPoint(0, 0), m_panel->size());
    const QRect seen = m_panel->mask().isEmpty() ? whole : m_panel->mask().boundingRect() & whole;
    return bottom ? whole.bottom() - seen.top() + 1 : seen.bottom() + 1;
}

void ColumnWindow::place()
{
    const int extent = panelExtent();
    // (what the panel reserves is already left free by the compositor)
    const Layer *layer = panelLayer();
    const int zone = layer ? std::max(0, layer->exclusionZone()) : 0;
    const int more = extent > 0 ? std::max(0, extent - zone) : 0;
    const bool top = m_location == Plasma::Types::TopEdge;
    m_layer->setMargins(QMargins(0, top ? more : 0, 0, top ? 0 : more));
    m_layer->setAnchors(Layer::Anchors(Layer::AnchorTop | Layer::AnchorBottom | (onLeft() ? Layer::AnchorLeft : Layer::AnchorRight)));
    m_layer->setExclusiveEdge(onLeft() ? Layer::AnchorLeft : Layer::AnchorRight);
    if (!m_reserves) {
        m_zone = 0;
    } else if (!m_pulled || m_zone == 0) {
        m_zone = m_breadth;
    }
    m_layer->setExclusiveZone(m_zone);
    m_layer->setDesiredSize(QSize(m_breadth, 0));

    // Round corners only where it touches nothing: over a panel that floats there is the desktop
    Qt::Edges borders = onLeft() ? Qt::RightEdge : Qt::LeftEdge;
    if (more > 0) {
        borders |= top ? Qt::TopEdge : Qt::BottomEdge;
    }
    setBorders(borders);

    if (!isVisible()) {
        // (near what it will be, so that it is not laid out twice)
        const QScreen *screen = m_panel ? m_panel->screen() : this->screen();
        resize(m_breadth, screen->size().height() - std::max(extent, zone));
    } else {
        resize(m_breadth, height());
        requestUpdate();
    }
}

bool ColumnWindow::shown() const
{
    return m_shown;
}

void ColumnWindow::open(bool quietly)
{
    if (m_shown) {
        // (the keyboard is in another window: KWin does not take it from there on request, but gives it to a window of the layer
        // shell that begins to accept it)
        if (!isActive()) {
            m_layer->setKeyboardInteractivity(Layer::KeyboardInteractivityNone);
            connect(
                this,
                &QQuickWindow::frameSwapped,
                this,
                [this] {
                    m_layer->setKeyboardInteractivity(Layer::KeyboardInteractivityOnDemand);
                    requestUpdate();
                },
                Qt::ConnectionType(Qt::QueuedConnection | Qt::SingleShotConnection));
            requestUpdate();
        }
        return;
    }
    m_shown = true;
    map(quietly);
    Q_EMIT shownChanged();
}

void ColumnWindow::dismiss()
{
    if (m_shown) {
        m_shown = false;
        hide();
        Q_EMIT shownChanged();
    }
}

void ColumnWindow::map(bool quietly)
{
    if (m_panel) {
        setScreen(m_panel->screen());
        m_layer->setScreen(m_panel->screen());
    }
    m_layer->setKeyboardInteractivity(quietly ? Layer::KeyboardInteractivityNone : Layer::KeyboardInteractivityOnDemand);
    m_layer->setActivateOnShow(!quietly);
    place();
    // (no movement when the animations are off: the compositor knows)
    KWindowEffects::slideWindow(this, onLeft() ? KWindowEffects::LeftEdge : KWindowEffects::RightEdge);
    show();
}

void ColumnWindow::remap()
{
    if (!m_shown) {
        return;
    }
    const bool quietly = !isActive();
    m_remapping = true;
    hide();
    map(quietly);
    m_remapping = false;
}

bool ColumnWindow::event(QEvent *event)
{
    switch (event->type()) {
    case QEvent::Close:
        event->ignore();
        Q_EMIT closeRequested();
        return true;
    case QEvent::DevicePixelRatioChange:
        Q_EMIT ratioChanged();
        break;
    case QEvent::MouseButtonPress:
    case QEvent::TouchBegin:
        // (opened quietly: from the first click on it is a window like the others)
        if (m_layer->keyboardInteractivity() == Layer::KeyboardInteractivityNone) {
            m_layer->setKeyboardInteractivity(Layer::KeyboardInteractivityOnDemand);
            requestUpdate();
        }
        break;
    case QEvent::FocusOut:
        if (!m_remapping) {
            // (a menu or a card of its own is still it)
            const QWindow *focus = QGuiApplication::focusWindow();
            const bool mine = focus && (focus == this || isAncestorOf(focus) || (focus->type() & Qt::Popup) == Qt::Popup);
            if (!mine && m_shown) {
                Q_EMIT left();
            }
        }
        break;
    default:
        break;
    }
    return PlasmaWindow::event(event);
}

} // namespace NgNotify

#include "moc_columnwindow.cpp"
