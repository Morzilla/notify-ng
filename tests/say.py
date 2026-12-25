#!/usr/bin/python3
# say.py KIND...: notifications as real programs send them, on the pretend session's bus
import dbus, os, sys, time, json
from dbus.mainloop.glib import DBusGMainLoop
assert os.environ["HOME"].startswith("/tmp/ngctl.")
from gi.repository import GLib
DBusGMainLoop(set_as_default=True); b = dbus.SessionBus()
o = dbus.Interface(b.get_object("org.freedesktop.Notifications", "/org/freedesktop/Notifications"), "org.freedesktop.Notifications")
H = os.environ["HOME"]; ART = "/home/daniele/ngwork/notify-bench/art/"
def n(app, title, text, actions=(), timeout=300, **hints):
    h = {k.replace("_", "-"): v for k, v in hints.items()}
    return o.Notify(app, 0, "", title, text, dbus.Array(actions, signature="s"), dbus.Dictionary(h, signature="sv"), timeout)
def chat(): n("Telegram", "Marta", "Va bene il preventivo? Se sì, chiamo oggi.", ["default", "Apri", "inline-reply", "Rispondi"], desktop_entry="org.telegram.desktop", category="im.received", x_kde_reply_placeholder_text="Rispondi a Marta")
def mail(): n("Slack", "Trasloco", "Quattro messaggi nuovi", desktop_entry="slack", category="im.received")
def inotify():
    open(H + "/n/inotify", "w").write("118 128"); global nid
    nid = n("Inotify", "Pochi osservatori di file", "Testo di KDE", ["1", "Aumenta limite istanze"], timeout=0, x_kde_appname="org.kde.kded.inotify", x_kde_eventId="inotifyinstancelow")
def lower(): open(H + "/n/inotify", "w").write("99 128")
def withdraw(): open(H + "/n/inotify", "w").write("99 128"); o.CloseNotification(nid)
def ease(): open(H + "/n/inotify", "w").write("99 128")
def battery(): open(H + "/n/battery", "w").write("/k|Cuffie WH-1000|18||17"); n("Gestione energetica", "Batteria", "x", x_kde_appname="powerdevil", x_kde_eventId="lowperipheralbattery")
def disk(): open(H + "/n/disk", "w").write("home 12400000000 500000000000")
def updates(): open(H + "/n/prepared-update", "w").write("[update]\nprepared_ids=" + "a;1;x;f," * 7)
def net():
    for i in range(3): n("Gestione rete", "La rete “Casa” è tornata", "Collegato %d" % i, x_kde_appname="networkmanagement", x_kde_eventId="ConnectionActivated"); time.sleep(0.5)
def timer(): n("Orologio", "Timer “Pasta” finito", "Erano nove minuti", desktop_entry="org.kde.konsole")
def jobend(): view.terminate(dbus.UInt32(0), "", dbus.Dictionary({}, signature="sv"))
def jobfail(): view.terminate(dbus.UInt32(100), "Il disco è pieno", dbus.Dictionary({}, signature="sv"))
def jobstay():
    import threading
def shot(): n("Spectacle", "Schermata salvata", "In Immagini", desktop_entry="org.kde.spectacle", x_kde_urls=dbus.Array(["file://" + ART + "terrazzo.jpg"], signature="s"))
def doc(): n("Firefox", "Preventivo cucina.pdf", "Scaricato", desktop_entry="org.mozilla.firefox", x_kde_urls=dbus.Array(["file://" + ART + "spese.png"], signature="s"))
def gone(): n("Firefox", "vecchio.zip", "Scaricato", desktop_entry="org.mozilla.firefox", x_kde_urls=dbus.Array(["file:///tmp/non-esiste.zip"], signature="s"))
def long(): n("Programma dal nome molto lungo", "Un titolo che non finisce mai e continua ancora oltre il bordo della colonna", "Un testo <b>in grassetto</b> &amp; lungo, " * 12, desktop_entry="org.kde.konsole")
def many():
    for i in range(14): n("App %d" % i, "Avviso numero %d" % i, "Il testo dell'avviso %d" % i, desktop_entry=("org.kde.konsole", "org.kde.dolphin")[i % 2]); time.sleep(0.4)
def job():
    import dbus.service
    s = dbus.Interface(b.get_object("org.kde.kuiserver", "/JobViewServer"), "org.kde.JobViewServerV2")
    p = s.requestView("org.kde.dolphin", 3, {"title": "Copia di Lisbona in Archivio", "immediate": True, "destUrl": "file:///home", "totalBytes": dbus.UInt64(4000000000), "processedBytes": dbus.UInt64(2560000000), "speed": dbus.UInt64(12000000), "percent": dbus.UInt32(64)})
    global view; view = dbus.Interface(b.get_object("org.kde.kuiserver", p), "org.kde.JobViewV3")
    view.update({"percent": dbus.UInt32(64), "descriptionLabel1": "File", "descriptionValue1": "tram.jpg"})
import dbus.service
def stay(): pass
for k in sys.argv[1:]:
    if k.startswith("wait"): time.sleep(float(k[4:])); continue
    globals()[k](); time.sleep(0.12)
print("said", *sys.argv[1:], flush=True)
if "stay" in sys.argv: sys.stdout.close(); os.close(1); os.close(2); GLib.MainLoop().run()
