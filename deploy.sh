#!/bin/sh
# Copy the NG files into the Plasma 6.8.4 source tree of this computer (the build takes them from it)
set -e
A=${A:-$HOME/bk-notif/rb/BUILD/plasma-workspace-6.8.4-build/plasma-workspace-6.8.4/applets}
cd "$(dirname "$0")"
put() { d=$1; shift; mkdir -p "$d"; for f in "$@"; do cmp -s "$f" "$d/$(basename "$f")" || cp "$f" "$d/"; done; }
put $A/notifications main.qml FullRepresentation.qml NotificationPopup.qml cpp/ngjobbridge.h cpp/ngjobbridge.cpp cpp/nghistory.h cpp/nghistory.cpp cpp/CMakeLists.txt
put $A/notifications/components components/*.qml
put $A/notifications/delegates delegates/*.qml
put $A/notifications/global global/Globals.qml
put $A/notifications/ng ng/*.qml
put $A/systemtray/qml systemtray/main.qml systemtray/ExpandedRepresentation.qml
put $A/devicenotifier/qml devicenotifier/DeviceItem.qml
