#!/usr/bin/env python3
"""fakejob.py: a copy job shown by Plasma's notifications, with nothing copied (for looking at the job's notification)"""
import subprocess, time
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
def call(path, iface, method, args, rtype=None):
    return bus.call_sync("org.kde.JobViewServer", path, iface, method, args, rtype, Gio.DBusCallFlags.NONE, -1)
path = call("/JobViewServer", "org.kde.JobViewServerV2", "requestView",
            GLib.Variant("(sia{sv})", ("org.kde.dolphin", 3, {})), GLib.VariantType("(o)")).unpack()[0]
def update(d):
    call(path, "org.kde.JobViewV3", "update", GLib.Variant("(a{sv})", (d,)))
G = 1024 ** 3; M = 1024 ** 2
total, done, files = 24 * G, 9 * G, 3144
update({"title": GLib.Variant("s", "Copia in corso"), "descriptionLabel1": GLib.Variant("s", "Sorgente"),
        "descriptionLabel2": GLib.Variant("s", "Destinazione"), "destUrl": GLib.Variant("s", "desktop:/"),
        "totalBytes": GLib.Variant("t", total), "totalFiles": GLib.Variant("t", 7860)})
for i in range(1, 61):
    speed = (11 + (i * 7) % 5 - (4 if 30 < i < 36 else 0)) * M
    done += speed * 15; files += 40
    name = "PXL_20261214_18%04d.jpg" % (3000 + i)
    update({"processedBytes": GLib.Variant("t", done), "speed": GLib.Variant("t", speed), "processedFiles": GLib.Variant("t", files),
            "percent": GLib.Variant("u", int(done * 100 / total)),
            "descriptionValue1": GLib.Variant("s", "mtp:/Pixel 7 Pro/Memoria condivisa interna/DCIM/Camera/" + name),
            "descriptionValue2": GLib.Variant("s", "desktop:/Camera/" + name)})
    time.sleep(0.3)
    if i in (20, 45, 60):
        subprocess.run(["spectacle", "-b", "-n", "-f", "-o", "/tmp/nn-%d.png" % i], capture_output=True)
call(path, "org.kde.JobViewV3", "terminate", GLib.Variant("(usa{sv})", (1, "", {})))
