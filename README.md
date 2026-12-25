# Notify NG

What Plasma notifies, in the look of NG. Two things live here:

- **`org.morzilla.ngnotify`**, a Plasma applet (`CMakeLists.txt`): a bell in the panel that opens a column at the side of
  the screen, from the top to the panel. At the top what goes on now and what waits to be solved, under it the history, at the
  foot "do not disturb". It also makes the popups.
- **`ng-notifyd`** (`service/`), which keeps the history on the disk and follows what it tells of (org.ng.Notify1).

The folders `systemtray`, `devicenotifier`, `osd`, `polkit` and `logout` are changes to Plasma's own parts, copied into its
source by `deploy.sh`. The applet needs none of them, not even the tray.

## The column

"Over the windows" (the usual way): it lies over them, and goes with a click elsewhere or with Esc. "Narrows the desktop": it
reserves its width, maximized windows get narrower and wide again when it closes; it stays open until it is closed, also over
a logout. The choice is in its heading and in the settings of the applet.

It is a surface of the layer shell, as Plasma's panels are (`cpp/columnwindow.*`). KWin gives the edges first to the panels as
long as the screen, then in the order in which the surfaces came. So the column is made anew when a panel is added, and no
panel has to make room for it.

What still waits or goes on is at the top ("Now"). Under it is one timeline, the newest first, on a rail (`ng/NgEntry.qml`): a node
with the sign of the kind (conversation, system, file), the days, the hours of today, and a broken stretch where nothing
happened for three hours or more. What he has not seen yet and the latest entries are open already, as many as fit in the
first look, three at least; the others are a line and open with a click. This is chosen when the column opens (`choose` in
`ng/NgColumn.qml`). What comes later is open too, and does not move what he is reading: a button over the list says how many
came. The signs over the list show one kind alone, with what waits or goes on; what comes in a hidden kind has its popup and
stays unread, and "clear" takes away only what is shown.

### The captures

A click on what Spectacle told opens its captures in the column (`ng/NgShots.qml`). `ng/NgCaptures.qml` finds the picture of
each: the file it was saved to, or for the clipboard the one that came into Klipper's history, as Spectacle puts them there,
within four seconds of the notification. ng-notifyd keeps when each repeat was (`shots`). For what an older version merged into
one entry it is what Spectacle put there in between, which is less certain. `cpp/ngclips.*` reads Klipper's own database, open in
the same process, only while Klipper is there; no copies are kept. "Save" writes into Spectacle's folder and never over a file.
One that is taken away can be had back for seven seconds (a button over the page, or Ctrl+Z); then it goes, one of the clipboard also
from Klipper's history.

## Plasma's own applet

In one plasmashell there is one notification server, that of Plasma's library, whichever applet shows it. What would be there
twice are popups and bells, so Plasma's applet is stopped in every system tray while this one is in a panel
(`cpp/stocknotifications.*`). Nothing of it is written in the settings: taken away, or uninstalled, Plasma's applet is back.

## Building

    cmake -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build

It uses Plasma's library of the notifications: it is to be built again for every version of Plasma (this is for 6.8).
