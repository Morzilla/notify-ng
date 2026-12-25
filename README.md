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

## Categories, pinned, put off, silenced

What the column can do with an entry, from under it (all of it is described at the top of `cpp/nghistory.h`, and the calls of the
service in `service/src/service.h`):

- **Categories** (`cpp/ngsort.*`, tables): messages, mail, files, calendar, jobs and updates, system, web sites. They are found when
  an entry is shown, from KDE's event, the program's hint and its desktop file, so old entries follow a correction. What is
  private does not depend on them. Corrections are in `~/.config/ngnotifyrc`, by program or by one of its events.
- **Pinned and put off** are fields of the entry in the history file; an earlier ng-notifyd reads it and has them as memories. The
  service wakes up at the moment (also after a sleep, or when the clock is set), and the panel says so once, with an ordinary notification,
  which "do not disturb" holds back like the others.
- **The words of a private one** that is pinned or put off are written only after he agreed (`KeepChosen`), and go with it.
- **Silence** of a program is a rule of our own with an end; Plasma's settings are not touched. What is critical still has a popup.
- **Codes to log in with** (`service/src/codes.*`) are never written: a dot stands for each digit.

Tests: `service/tests/run.py NG-NOTIFYD [AN-EARLIER-ONE]` and, built with `-DNG_TESTS=ON`, `bin/sorttest`.

## Plasma's own applet

In one plasmashell there is one notification server, that of Plasma's library, whichever applet shows it. What would be there
twice are popups and bells, so Plasma's applet is stopped in every system tray while this one is in a panel
(`cpp/stocknotifications.*`). Nothing of it is written in the settings: taken away, or uninstalled, Plasma's applet is back.

## Building

    cmake -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build

It uses Plasma's library of the notifications: it is to be built again for every version of Plasma (this is for 6.8).
