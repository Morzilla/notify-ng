#!/usr/bin/python3
# kw.py JS...   runs a script in the hidden KWin (say(text) prints); kw.py geo LABEL prints every window
import dbus, dbus.service, os, sys
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
assert os.environ["HOME"].startswith("/tmp/ngctl.") and "/tmp/ngctl." in os.environ["DBUS_SESSION_BUS_ADDRESS"]
DBusGMainLoop(set_as_default=True); b = dbus.SessionBus(); loop = GLib.MainLoop(); me = "ng.kw%d" % os.getpid(); name = dbus.service.BusName(me, b)
class O(dbus.service.Object):
    @dbus.service.method("ng.kw", in_signature="s")
    def say(self, t):
        if t == "END": loop.quit()
        else: print("GEO", t, flush=True)
o = O(b, "/kw")
GEO = 'for (const w of workspace.stackingOrder) { const g = w.frameGeometry; if (!w.deleted) say("%s " + w.resourceClass + " |" + w.caption.slice(0, 30) + "| " + Math.round(g.width) + "x" + Math.round(g.height) + "+" + Math.round(g.x) + "+" + Math.round(g.y) + " layer " + w.layer + (w.active ? " ACTIVE" : "") + (w.fullScreen ? " FULL" : "")); }'
src = GEO % sys.argv[2] if sys.argv[1] == "geo" else (open(os.path.dirname(os.path.abspath(__file__)) + "/js/" + sys.argv[1][1:] + ".js").read() if sys.argv[1][0] == "@" else " ".join(sys.argv[1:]))
f = os.environ["HOME"] + "/k%d.js" % os.getpid(); open(f, "w").write('function say(t) { callDBus("%s", "/kw", "ng.kw", "say", String(t)); }\n%s\nsay("END");' % (me, src))
s = dbus.Interface(b.get_object("org.kde.KWin", "/Scripting"), "org.kde.kwin.Scripting")
i = s.loadScript(f, "k%d" % os.getpid(), signature="ss"); dbus.Interface(b.get_object("org.kde.KWin", "/Scripting/Script%d" % i), "org.kde.kwin.Script").run(reply_handler=lambda *a: None, error_handler=print)
GLib.timeout_add(3000, loop.quit); loop.run()
