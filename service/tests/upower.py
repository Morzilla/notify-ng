#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# upower.py BUS MODE-FILE: a pretend UPower with one keyboard at 15 %; the file says how it answers: ok, err, half (the list, but not the device), slow
import dbus, dbus.mainloop.glib, dbus.service, sys, time
from gi.repository import GLib
dbus.mainloop.glib.DBusGMainLoop(set_as_default=True); b = dbus.bus.BusConnection(sys.argv[1])
def mode(): return open(sys.argv[2]).read().strip()
def fail(): raise dbus.DBusException("no", name="org.freedesktop.UPower.Error.GeneralError")
class UPower(dbus.service.Object):
    @dbus.service.method("org.freedesktop.UPower", out_signature="ao")
    def EnumerateDevices(self):
        if mode() == "slow": time.sleep(2)
        if mode() == "err": fail()
        return [dbus.ObjectPath("/d/keyboard")]
class Device(dbus.service.Object):
    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        if mode() == "half": fail()
        return dbus.Dictionary({"Type": dbus.UInt32(6), "State": dbus.UInt32(2), "IsPresent": True, "Percentage": 15.0, "BatteryLevel": dbus.UInt32(1), "Model": "Tastiera"}, signature="sv")
UPower(b, "/org/freedesktop/UPower"); Device(b, "/d/keyboard"); name = dbus.service.BusName("org.freedesktop.UPower", b); GLib.MainLoop().run()
