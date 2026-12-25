#!/bin/bash
# m.sh GROUP: the matrix of the hidden tests, two sessions at a time; out/GROUP-*.png and .sum
# (needs the hidden bench, ~/ngwork/colonna/bench: run.sh, uidrv.so, in, win.py, say.py; these files belong in that folder)
cd /home/daniele/ngwork/colonna/bench; O=$PWD/out; Y="sh:python3 $PWD/say.py"; G="sh:python3 $PWD/kw.py geo"
S="$Y inotify chat mail battery updates net timer shot doc job stay > /dev/null 2>&1 &"
WM='org.kde.konsole "Finestra grande|max";org.kde.dolphin "Finestra piccola|active"'
one(){ local n=$1; shift; ( bash r.sh $n "$1" > out/$n.sum 2>&1 ) & }
case $1 in
look)
  SCHEME=Dark WINS="$WM" one look-Dark "$S;wait:6000;screen:$O/look-Dark-popups.png;$G closed;bell;wait:900;screen:$O/look-Dark.png;$G open;texts;focus;wins;js:setMode(true);wait:900;screen:$O/look-Dark-reserve.png;$G reserve;sh:true;js:closeColumn();wait:900;$G after;screen:$O/look-Dark-after.png;leave"
  SCHEME=Light WINS="$WM" one look-Light "$S;wait:6000;bell;wait:900;screen:$O/look-Light.png;js:setMode(true);wait:900;screen:$O/look-Light-reserve.png;$G reserve;leave"
  wait;;
panels)
  for p in top left right; do PANEL=$p SCHEME=Dark WINS="$WM" one panel-$p "$S;wait:5000;bell;wait:900;$G open;screen:$O/panel-$p.png;js:setMode(true);wait:900;$G reserve;screen:$O/panel-$p-reserve.png;leave"; [ $p = left ] && wait; done; wait;;
arrive)
  WINS="$WM" one arrive "$Y plain crit;wait:500;wins:closed, two popups;screen:$O/arrive-1.png;js:unreadCount;bell;wait:300;wins:open, none;$Y chat stay > /dev/null 2>&1 &;wait:1200;wins:open, chat came;texts;screen:$O/arrive-2.png;js:unreadCount;js:closeColumn();wait:700;wins:closed again, none;js:unreadCount;$Y plain;wait:500;wins:closed, one new popup;js:unreadCount;wait:7000;wins:gone;leave"
  WINS='org.kde.konsole "Finestra grande|max";org.kde.dolphin "Finestra piccola|active"' one outside "$G before;bell;wait:600;$G open;focus;in:move 200 300 click;wait:500;isopen;$G clicked outside;bell;in:key 1;wait:400;isopen;$G escape;bell;js:setMode(true);wait:500;in:move 200 300 click;wait:500;isopen;$G reserve and clicked outside;in:key 30;in:move 1700 500 click;wait:300;focus;in:key 1;wait:500;isopen;$G escape;leave"
  wait
  WINS='org.kde.konsole "Finestra grande|max"' one full "js:setMode(true);bell;wait:600;$G open;sh:python3 $PWD/kw.py @full;wait:900;$G full;js:columnCovered;$Y plain;wait:400;wins:covered, plain, none;js:unreadCount;$Y crit;wait:500;wins:covered, critical, one;screen:$O/full-1.png;sh:python3 $PWD/kw.py @unfull;wait:900;js:columnCovered;wins:not covered, none;screen:$O/full-2.png;leave"
  MODE=open WINS="$WM" one login "isopen;$G login;screen:$O/login.png;focus;in:move 1700 500 click;wait:300;focus;$G clicked;leave"
  wait;;
addrm)
  L="js:1"
  NOAPPLET=1 WINS="$WM" one addrm "$Y plain;wait:600;wins:stock alone, one;sh:python3 $PWD/ev.py @add;wait:1500;screen:$O/addrm-1.png;wins:added, one;$Y mail;wait:600;wins:added, one more;js:Notifications.Globals.stock !== null;wait:300;bell;wait:500;screen:$O/addrm-2.png;js:closeColumn();wait:400;sh:python3 $PWD/ev.py @remove;wait:2500;wins:removed;screen:$O/addrm-3.png;$Y net;wait:300;wins:removed, stock's popups, three more;screen:$O/addrm-4.png;leave"
  PATCHED=1 WINS="$WM" one patched "$Y plain;wait:600;wins:one;screen:$O/patched-1.png;js:Notifications.Globals.stock === null;bell;wait:500;screen:$O/patched-2.png;leave"
  wait;;
size)
  SIZE=1280x800 FLOAT=0 SCHEME=Light WINS="$WM" one size-1280 "$S;wait:5000;bell;wait:900;$G open;screen:$O/size-1280.png;js:setMode(true);wait:900;$G reserve;screen:$O/size-1280-reserve.png;leave"
  SIZE=1920x1200 WINS="$WM" one size-15 "sh:kscreen-doctor output.1.scale.1.5 2>&1 | tail -2;wait:1500;js:Screen.devicePixelRatio;$S;wait:5000;bell;wait:900;$G open;screen:$O/size-15.png;js:setMode(true);wait:900;$G reserve;screen:$O/size-15-reserve.png;leave"
  wait
  FLOAT=0 FONT="Noto Sans,14" WINS="$WM" one size-font "$S;wait:5000;bell;wait:900;$G open;screen:$O/size-font.png;leave"
  FLOAT=0 WINS="$WM" one size-attached "$S;wait:5000;bell;wait:900;$G open;screen:$O/size-attached.png;js:setMode(true);wait:900;$G reserve;screen:$O/size-attached-reserve.png;leave"
  wait;;
newpanel)
  WINS="$WM" one newpanel "js:setMode(true);bell;wait:600;$G open;sh:python3 $PWD/ev.py @newpanel;wait:300;$G right after;wait:2500;$G later;screen:$O/newpanel.png;sh:python3 $PWD/ev.py @left;wait:2500;$G moved left;screen:$O/newpanel-2.png;isopen;leave"
  GS= WINS="$WM" one shortcut "js:Plasmoid.globalShortcut = 'Meta+N';wait:500;in:down 125 key 49 up 125;wait:700;isopen;focus;$G meta n;in:down 125 key 49 up 125;wait:700;isopen;$G again;leave"
  wait;;
scale)
  SIZE=1920x1200 WINS="$WM" one size-15 "sh:kscreen-doctor output.1.scale.1.5 2>&1 | tail -2;wait:1500;js:Screen.devicePixelRatio;$S;wait:5000;bell;wait:900;$G open;screen:$O/size-15.png;js:setMode(true);wait:900;$G reserve;screen:$O/size-15-reserve.png;leave"
  wait;;
count)
  # what the bell counts: not what has a popup, but also when a critical one waits; nothing once it was looked at
  WINS="$WM" one count "js:unreadCount;$Y crit plain;wait:500;js:unreadCount;js:ngRows.pressing;wait:8000;js:unreadCount;screen:$O/count.png@1500,1000,420,80;$Y chat;wait:900;js:unreadCount;bell;wait:500;js:unreadCount;js:closeColumn();wait:500;js:unreadCount;js:ngRows.pressing;wins:closed;$Y net;wait:1000;js:unreadCount;leave"
  wait;;
last)
  WINS="$WM" one click "in:move 1789 1055 click;wait:700;isopen;in:move 1789 1055 click;wait:700;isopen;in:move 1789 1055 click;wait:700;isopen;in:move 1888 30 click;wait:900;js:Plasmoid.configuration.reserve;$G by the switch;in:move 1889 30 click;wait:700;isopen;js:Plasmoid.configuration.open;$G closed by the cross;in:move 1789 1055 click;wait:700;in:move 1814 30 click;wait:700;js:Plasmoid.configuration.reserve;in:move 300 300 click;wait:600;isopen;leave"
  PRE2='kwriteconfig6 --file $HOME/.config/kdeglobals --group KDE --key AnimationDurationFactor 0; ' LANG_=en_US.UTF-8 WINS="$WM" one still "js:Kirigami.Units.longDuration;$Y crit chat > /dev/null 2>&1;$S;wait:5000;bell;wait:300;isopen;screen:$O/still-en.png;js:closeColumn();wait:100;isopen;leave"
  wait
  WINS="$WM" one fit "sh:python3 $PWD/ev.py @fit;wait:1500;bell;wait:700;$G open;js:setMode(true);wait:1200;$G reserve;screen:$O/fit.png;leave"
  WINS="$WM" one critnow "$Y crit;wait:500;bell;wait:600;screen:$O/critnow.png;focus;key:Down;focus;key:Delete;wait:500;texts;wins:after;leave"
  wait;;
gap)
  # a popup that waits is on the screen once, whoever has the bell: Plasma's, ours, Plasma's again
  NOAPPLET=1 WINS="$WM" one gap "$Y crit;wait:500;wins:stock alone, one;sh:python3 $PWD/ev.py @add;wait:700;wins:added, the same one;screen:$O/gap-1.png;$Y plain;wait:500;wins:added, two;sh:python3 $PWD/ev.py @remove;wait:700;wins:removed;screen:$O/gap-2.png;$Y plain;wait:500;wins:removed, one more;screen:$O/gap-3.png;leave"
  NOAPPLET=1 WINS="$WM" one gap2 "sh:python3 $PWD/ev.py @add;wait:900;$Y plain;wait:400;wins:added, one;sh:python3 $PWD/ev.py @remove;wait:61000;wins:after the undo time;$Y plain;wait:500;wins:one of stock;screen:$O/gap-4.png;sh:python3 $PWD/ev.py @add;wait:900;$Y plain;wait:500;wins:added again;js:unreadCount;bell;wait:600;isopen;leave"
  wait;;
keys)
  # keyboard, screen reader, do not disturb; a floating panel without maximized windows; the settings page
  WINS='org.kde.dolphin "Finestra piccola|active"' one keys "$Y crit chat timer net;wait:900;bell;wait:700;screen:$O/keys-1.png;focus;key:Down;focus;key:Down;focus;key:Down;focus;key:Tab;focus;key:Down,Down;focus;key:Delete;wait:500;focus;a11y;screen:$O/keys-2.png;key:Esc;wait:500;isopen;$G closed;js:Notifications.Globals.inhibited;bell:middle;wait:500;js:Notifications.Globals.inhibited;screen:$O/keys-3.png;$Y plain;wait:500;wins:do not disturb, no popup;js:unreadCount;bell;wait:600;screen:$O/keys-4.png;leave"
  SCHEME=Light WINS='org.kde.dolphin "Finestra piccola|active"' one float "$S;wait:5000;bell;wait:700;screen:$O/float.png;$G open;js:setMode(true);wait:700;screen:$O/float-reserve.png;$G reserve;js:closeColumn();wait:500;js:Plasmoid.internalAction('configure').trigger();wait:2500;wins:settings;screen:$O/settings.png;leave"
  wait;;
esac
