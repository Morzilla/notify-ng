#!/bin/sh
# Copy the NG files into the Plasma 6.8.4 source tree of this computer (the build takes them from it).
# (The notifications are an applet of their own now, built from CMakeLists.txt here: Plasma's own is left as it is.)
set -e
A=${A:-$HOME/bk-notif/rb/BUILD/plasma-workspace-6.8.4-build/plasma-workspace-6.8.4/applets}
cd "$(dirname "$0")"
put() { d=$1; shift; mkdir -p "$d"; for f in "$@"; do cmp -s "$f" "$d/$(basename "$f")" || cp "$f" "$d/"; done; }
put $A/systemtray/qml systemtray/main.qml systemtray/ExpandedRepresentation.qml
put $A/devicenotifier/qml devicenotifier/DeviceItem.qml
