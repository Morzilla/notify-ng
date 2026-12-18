#!/bin/sh
# Copy the NG files into the Plasma 6.8.4 source tree on the laptop (the build there takes them from it)
set -e
H=${H:?set H=user@computer}
K=~/.ssh/id_ed25519_f45test
A=bk-notif/rb/BUILD/plasma-workspace-6.8.4-build/plasma-workspace-6.8.4/applets
cd "$(dirname "$0")"
tar cf - components delegates NotificationPopup.qml global/Globals.qml | ssh -i $K $H "tar xf - -C $A/notifications"
tar cf - -C cpp ngjobbridge.h ngjobbridge.cpp | ssh -i $K $H "tar xf - -C $A/notifications"
tar cf - -C systemtray main.qml | ssh -i $K $H "tar xf - -C $A/systemtray/qml"
tar cf - -C devicenotifier DeviceItem.qml | ssh -i $K $H "tar xf - -C $A/devicenotifier/qml"
ssh -i $K $H "cd $A/notifications && grep -q ngjobbridge CMakeLists.txt || { sed -i 's/^    notificationapplet.cpp$/    notificationapplet.cpp\n    ngjobbridge.cpp\n    ngjobbridge.h/' CMakeLists.txt; sed -i 's/^                      Qt::Gui$/                      Qt::Gui\n                      Qt::DBus/' CMakeLists.txt; }; grep -n 'ngjobbridge\|Qt::DBus' CMakeLists.txt"
