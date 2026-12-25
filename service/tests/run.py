#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
# run.py PATH-OF-ng-notifyd: the service on a bus of its own, in a home of its own, with numbers of our own
import json, os, subprocess, sys, tempfile, time
import dbus
T = tempfile.mkdtemp(prefix="ngnotify."); os.makedirs(T + "/n")
env = dict(os.environ, HOME=T, XDG_CONFIG_HOME=T + "/c", XDG_STATE_HOME=T + "/s", NG_NOTIFY_TEST=T + "/n"); os.makedirs(T + "/c")
open(T + "/bus.conf", "w").write('<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd"><busconfig><type>session</type><listen>unix:dir=%s</listen><auth>EXTERNAL</auth><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>' % T)
bus = subprocess.Popen(["dbus-daemon", "--config-file=" + T + "/bus.conf", "--print-address", "--nofork"], stdout=subprocess.PIPE, text=True)
env["DBUS_SESSION_BUS_ADDRESS"] = bus.stdout.readline().strip()
conn = dbus.bus.BusConnection(env["DBUS_SESSION_BUS_ADDRESS"])
def put(name, text): open(T + "/n/" + name, "w").write(text)
proc = None
def start():
    global proc
    proc = subprocess.Popen([sys.argv[1]], env=env)
    for i in range(100):
        if conn.name_has_owner("org.ng.Notify1"): break
        time.sleep(0.05)
    return dbus.Interface(conn.get_object("org.ng.Notify1", "/org/ng/Notify1", introspect=False), "org.ng.Notify1")
def stop(): proc.terminate(); proc.wait()
n = bad = 0
def entries(**want): return [e for e in json.loads(s.List())["entries"] if all(e.get(k) == v for k, v in want.items())]
def check(what, ok, more=""):
    global n, bad
    n += 1; bad += not ok
    print("ok  " if ok else "FAIL", what, more if not ok else "")
def record(**k): s.Record(json.dumps(k))
try:
    put("inotify", "60 128"); put("disk", "home 100000000000 500000000000\n"); put("battery", "")
    s = start(); s.Refresh(); check("nothing wrong, nothing told", entries() == [], entries())
    put("inotify", "118 128")
    record(key="a:1", group="system", rc="org.kde.kded.inotify", event="inotifyinstancelow", title="KDE's words")
    e = entries(watch="inotify"); check("92 %: open, tied to KDE's notification", len(e) == 1 and e[0]["state"] == "open" and e[0]["value"] == 92 and e[0]["keys"] == ["a:1"] and len(entries()) == 1, e)
    s.Closed("a:1"); check("closing its popup leaves it", len(entries(watch="inotify", state="open")) == 1)
    put("inotify", "99 128"); s.Refresh(); e = entries(watch="inotify")[0]
    check("77 %: eased, with the peak", e["state"] == "eased" and e["value"] == 77 and e["peak"] == 92, e)
    s.Clear(); check("Clear leaves what is open", len(entries(watch="inotify")) == 1)
    check("raise", s.Act(e["id"], "raise") == "done"); e = entries(watch="inotify")[0]
    check("solved for good at 39 %", e["state"] == "solved" and e["value"] == 39 and e["limit"] == 256, e)
    put("inotify", "99 512"); s.Refresh(); check("limit not written: until the restart", entries(watch="inotify")[0]["state"] == "untilRestart", entries())
    stop(); s = start(); check("still there after a restart of the service", len(entries(watch="inotify")) == 1)
    put("inotify", "480 512"); s.Refresh(); e = entries(watch="inotify"); check("wrong again: the same entry, the second time", len(e) == 1 and e[0]["state"] == "open" and e[0]["count"] == 2 and e[0]["peak"] == 94, e)
    s.Dismiss(e[0]["id"]); s.Refresh(); check("ignored: quiet while it lasts", entries(watch="inotify")[0]["state"] == "ignored")
    record(key="a:9", group="system", rc="org.kde.kded.inotify", event="inotifyinstancelow", title="x"); check("... also when KDE tells again", len(entries()) == 1 and entries()[0]["state"] == "ignored", entries())
    put("inotify", "100 512"); s.Refresh(); check("forgotten when it goes well", entries(watch="inotify") == [], entries())
    put("inotify", ""); s.Refresh(); check("cannot be read, nothing open: nothing", entries() == [])
    put("inotify", "500 512"); s.Refresh(); put("inotify", ""); s.Refresh(); check("cannot be read while open: says so", entries()[0]["state"] == "unknown", entries())
    put("inotify", "10 512"); s.Refresh(); s.Clear(); s.Dismiss(entries()[0]["id"]); s.Refresh(); check("dismissed while eased, gone", entries() == [], entries())
    put("battery", "/m|Tastiera|18||6\n/own|Batteria|50||2\n"); s.Refresh(); e = entries(watch="battery"); check("a keyboard at 18 %", len(e) == 1 and e[0]["name"] == "Tastiera", e)
    put("battery", "/m|Tastiera|12||6\n"); s.Refresh(); check("its lowest", entries(watch="battery")[0]["peak"] == 12)
    put("battery", "/m|Tastiera|13|charging|6\n"); s.Refresh(); check("charging: solved", entries(watch="battery")[0]["state"] == "solved")
    put("battery", "/x|Mouse|5||5\n"); s.Refresh(); put("battery", ""); s.Refresh(); check("switched off: a memory", entries(thing="/x")[0]["state"] == "past")
    put("disk", "home 3000000000 500000000000\n"); s.Refresh(); check("3 GB free: open", entries(watch="disk")[0]["state"] == "open")
    put("disk", "home 52000000000 500000000000\n"); s.Refresh(); check("52 of 500 GB: eased, not over", entries(watch="disk")[0]["state"] == "eased")
    put("disk", "home 90000000000 500000000000\n"); s.Refresh(); check("90 GB: solved", entries(watch="disk")[0]["state"] == "solved")
    put("prepared-update", "[update]\nprepared_ids=a;1;x;f,b;2;x;f,\n"); s.Refresh(); check("two updates", entries(watch="updates")[0]["value"] == 2, entries(watch="updates"))
    os.unlink(T + "/n/prepared-update"); s.Refresh(); check("installed: solved", entries(watch="updates")[0]["state"] == "solved")
    s.Clear(); check("Clear takes the rest", entries() == [], entries())
    record(key="a:20", group="chat", app="org.telegram.desktop", appName="Telegram", title="Marta", text="segreto")
    e = entries(group="chat")[0]; raw = open(T + "/s/ng-notify/history.json").read()
    check("a message: neither who nor what", "title" not in e and "text" not in e and "Marta" not in raw and "segreto" not in raw, e)
    check("the file is the user's alone", oct(os.stat(T + "/s/ng-notify/history.json").st_mode & 0o777) == "0o600")
    s.SetRule("keepText", dbus.Boolean(True, variant_level=1)); record(key="a:21", group="chat", app="t", title="Marta", text="testo"); check("kept when he wants it", entries(title="Marta")[0]["text"] == "testo")
    for i in range(3): record(key="a:%d" % (30 + i), group="system", app="nm", title="Rete tornata", text="x")
    e = entries(title="Rete tornata"); check("three times the same: one entry", len(e) == 1 and e[0]["count"] == 3, e)
    record(key="a:32", group="system", app="nm", title="Rete tornata ora", text="y"); check("replaced: the same entry", len(entries(app="nm")) == 1 and entries(app="nm")[0]["title"] == "Rete tornata ora", entries(app="nm"))
    s.Closed("a:32"); check("closed by him: gone", entries(app="nm") == [])
    s.SetRule("keepSilent", dbus.Boolean(False, variant_level=1)); record(key="a:40", group="system", title="zitto", silent=True); check("silent ones not kept if he does not want", entries(title="zitto") == [])
    old = int((time.time() - 20 * 86400) * 1000); stop()
    f = T + "/s/ng-notify/history.json"; l = json.load(open(f)); l.append(dict(id="old", group="system", state="past", updated=old, title="old")); l.append(dict(id="was", group="system", state="solved", solvedAt=old, updated=int(time.time() * 1000), title="was")); json.dump(l, open(f, "w"))
    s = start(); check("20 days old: gone", entries(id="old") == []); check("solved long ago: a memory", entries(id="was")[0]["state"] == "past")
    t = time.time()
    for i in range(600): record(key="b:%d" % i, group="file", title="f%d" % i)
    t = time.time() - t; check("at most 500", len(entries()) == 500, len(entries())); print("     600 records in %.2f s" % t)
    try: s.Record("no"); check("nonsense refused", False)
    except dbus.DBusException: check("nonsense refused", True)
    stop(); open(f, "w").write("{broken"); s = start(); check("a broken file: kept beside, a new one begun", entries() == [] and os.path.exists(T + "/s/ng-notify/history.unread.json"))
finally:
    stop(); bus.terminate()
print("%d checks, %d failed" % (n, bad)); sys.exit(bad > 0)
