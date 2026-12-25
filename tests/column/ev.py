#!/usr/bin/python3
# ev.py JS: a script for the hidden plasmashell (add and remove widgets and panels)
import dbus, os, sys
assert os.environ["HOME"].startswith("/tmp/ngctl.") and "/tmp/ngctl." in os.environ["DBUS_SESSION_BUS_ADDRESS"]
o = dbus.SessionBus().get_object("org.kde.plasmashell", "/PlasmaShell")
print("ev:", o.evaluateScript((open(os.path.dirname(os.path.abspath(__file__)) + "/js/" + sys.argv[1][1:] + ".js").read() if sys.argv[1][0] == "@" else " ".join(sys.argv[1:])), dbus_interface="org.kde.PlasmaShell"))
