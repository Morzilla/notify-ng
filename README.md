# Notify NG

A notification centre for KDE Plasma 6: a bell in the panel that opens a column with what goes on now and a timeline of what
was notified. Part of the NG desktop.

![The column: the timeline and the page of the captures, dark and light](docs/column.png)

Two things live here:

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
with the sign of its category, the days, the hours of today, and a broken stretch where nothing
happened for three hours or more. What he has not seen yet and the latest entries are open already, as many as fit in the
first look, three at least; the others are a line and open with a click. This is chosen when the column opens (`choose` in
`ng/NgColumn.qml`). What comes later is open too, and does not move what he is reading: a button over the list says how many
came. The buttons over the list show some categories alone, only what is new or only what can still be answered (`ng/NgSift.qml`),
always with what waits or goes on; a line at the end says how many are hidden. What comes and is not shown has its popup and
stays unread, and "clear" takes away only what is shown. No filter is remembered when the column closes. A click on the day over
the list goes to another one, Ctrl+F or / looks for words.

### The captures

A click on what Spectacle told opens its captures in the column (`ng/NgShots.qml`). `ng/NgCaptures.qml` finds the picture of
each: the file it was saved to, or for the clipboard the one that came into Klipper's history, as Spectacle puts them there,
within four seconds of the notification. ng-notifyd keeps when each repeat was (`shots`). For what an older version merged into
one entry it is what Spectacle put there in between, which is less certain. `cpp/ngclips.*` reads Klipper's own database, open in
the same process, only while Klipper is there; no copies are kept. "Save" writes into Spectacle's folder and never over a file.
One that is taken away can be had back for seven seconds (a button over the page, or Ctrl+Z); then it goes, one of the clipboard also
from Klipper's history.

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

## What it keeps

The history stays on this computer, in `~/.local/state/ng-notify/history.json`. The texts of chats and mails are not written
there, unless he agreed to that for the ones he pins or puts off; a code to log in with is never written. Pictures copied to the
clipboard are read from Klipper's own history; no copies are made.

## Building

Needs Qt 6.10, KDE Frameworks 6.30, LayerShellQt and Plasma 6.8 (development files), and Qt's SQLite driver to run.

    cmake -B build -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build
    sudo cmake --install build

It uses Plasma's library of the notifications, so it is to be built again for every version of Plasma. The tests of the service
run with `python3 service/tests/run.py build/bin/ng-notifyd`. The scripts in `tests/` and `push.sh` belong to one computer's test bench: they are here for
reference and have its paths in them.

## State

Early: used on one computer (Fedora 45, Plasma 6.8.4), otherwise tested in hidden sessions. There are no packages yet. Texts are in
Italian and English.

## Licence

Parts come from KDE's Plasma Workspace and keep their authors and licences, as each file says. What is new is
GPL-2.0-or-later. The texts are in `LICENSES`.
