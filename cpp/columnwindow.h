/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QPointer>
#include <QTimer>
#include <qqmlregistration.h>

#include <PlasmaQuick/PlasmaWindow>

#include <Plasma/Plasma>

namespace LayerShellQt
{
class Window;
}

namespace NgNotify
{

// The window of the column: at one side of the screen, from the top to the panel. A surface of the layer shell, as the
// panels are: the compositor gives it the height that is free, and on request takes its width from the other windows.
class ColumnWindow : public PlasmaQuick::PlasmaWindow
{
    Q_OBJECT
    QML_ELEMENT
    /** The window the bell is in, and where that panel lies. */
    Q_PROPERTY(QWindow *panel READ panel WRITE setPanel NOTIFY panelChanged)
    Q_PROPERTY(Plasma::Types::Location location MEMBER m_location WRITE setLocation NOTIFY locationChanged)
    Q_PROPERTY(int breadth MEMBER m_breadth WRITE setBreadth NOTIFY breadthChanged)
    /** Its width is taken from the maximized windows. Otherwise it lies over them, and goes when one clicks elsewhere. */
    Q_PROPERTY(bool reserves MEMBER m_reserves WRITE setReserves NOTIFY reservesChanged)
    /** He is pulling its edge: the other windows get their new width when he lets it go. */
    Q_PROPERTY(bool pulled MEMBER m_pulled WRITE setPulled NOTIFY pulledChanged)
    Q_PROPERTY(bool onLeft READ onLeft NOTIFY locationChanged)
    /** It is open (also for the moment in which its surface is made anew). */
    Q_PROPERTY(bool shown READ shown NOTIFY shownChanged)
    /** There is a panel on a screen. (With its screen goes the panel, and the applet stays.) */
    Q_PROPERTY(bool panelThere READ panelThere NOTIFY panelThereChanged)
    /** The true scale. Screen.devicePixelRatio is a whole number, also at 1.5. */
    Q_PROPERTY(qreal ratio READ ratio NOTIFY ratioChanged)

public:
    ColumnWindow();
    ~ColumnWindow() override;

    QWindow *panel() const;
    void setPanel(QWindow *panel);
    void setLocation(Plasma::Types::Location location);
    void setBreadth(int breadth);
    void setReserves(bool reserves);
    void setPulled(bool pulled);
    bool onLeft() const;
    bool shown() const;
    bool panelThere() const;
    qreal ratio() const;

    /** @p quietly: at the login, it does not take the keyboard from the window he is in. */
    Q_INVOKABLE void open(bool quietly = false);
    Q_INVOKABLE void dismiss();
    /**
     * A surface of the layer shell cannot go to another screen, and the edges are given in the order in which the surfaces
     * came: made anew it comes after every panel, and none of them has to make room for it.
     */
    Q_INVOKABLE void remap();

Q_SIGNALS:
    void panelChanged();
    void locationChanged();
    void breadthChanged();
    void reservesChanged();
    void pulledChanged();
    void shownChanged();
    void panelThereChanged();
    void ratioChanged();
    /** Another window has the keyboard now. */
    void left();
    /** The compositor or a key of it closes it. */
    void closeRequested();

protected:
    bool event(QEvent *event) override;

private:
    void place();
    void map(bool quietly);
    LayerShellQt::Window *panelLayer() const;
    int panelExtent() const;
    bool panelHides() const;
    void lookAtPanel();

    LayerShellQt::Window *m_layer;
    QPointer<QWindow> m_panel;
    QPointer<QObject> m_panelItem;
    QTimer m_settle;
    Plasma::Types::Location m_location = Plasma::Types::Floating;
    int m_breadth = 400;
    bool m_reserves = false;
    bool m_pulled = false;
    int m_zone = 0;
    bool m_shown = false;
    bool m_waits = false;
    bool m_remapping = false;
    bool m_panelThere = false;
};

} // namespace NgNotify
