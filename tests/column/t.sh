#!/bin/bash
# t.sh GROUP: what the checks of 2026-12-25 found, one group each (the same bench as m.sh)
B=/home/daniele/ngwork/colonna/bench; cd $B; O=$B/out; Y="sh:python3 $B/say.py"; G="sh:python3 $B/kw.py geo"; E="sh:python3 $B/ev.py"; T="sh:python3 $B/st.py"; S2="sh:python3 $B/screenall.py"
S="$Y inotify chat mail battery updates net timer shot doc long job stay > /dev/null 2>&1 &"
export WINS=${WINS-'org.kde.konsole "Finestra grande|max";org.kde.dolphin "Finestra piccola|active"'}
one(){ local n=$1; shift; ( bash r.sh $n "$1" > out/$n.sum 2>&1 ) & }
DN="js:Notifications.Globals.toggleDoNotDisturbMode()"; PL="js:Notifications.Globals.plasmoidItems"
case $1 in
lost)
 one lost "$T a;bell;wait:700;$Y unk;wait:600;wins:open, unknown sender, one;$Y low;wait:600;wins:open, low, two;$Y unkcrit;wait:600;wins:open, unknown critical, three;$Y plain crit;wait:700;wins:open, plain and crit go in, still three;texts;screen:$O/lost-1.png;js:closeColumn();wait:900;wins:closed, the three less what timed out;js:unreadCount;js:ngRows.pressing;screen:$O/lost-2.png;js:setMode(true);bell;wait:900;$Y unk;wait:700;wins:narrow, unknown;screen:$O/lost-3.png;leave"
 one vanish "$Y unkcrit crit;wait:600;wins:two critical shown;bell;wait:700;wins:open, the unknown stays;screen:$O/vanish.png;js:closeColumn();wait:900;wins:closed, the unknown stays;leave"
 wait;;
lost2)
 one full "js:setMode(true);bell;wait:600;sh:python3 $B/kw.py @full;wait:900;js:columnCovered;$Y plain;wait:500;wins:covered, plain, none;js:unreadCount;$Y unk;wait:500;wins:covered, unknown, one;$Y crit;wait:500;wins:covered, critical, two;screen:$O/full-1.png;sh:python3 $B/kw.py @unfull;wait:900;js:columnCovered;wins:not covered;leave"
 one noprog "sh:kwriteconfig6 --file \$HOME/.config/plasmanotifyrc --group Applications --group org.kde.konsole --key ShowInHistory false --notify;wait:900;js:notificationSettings.historyBlacklistedApplications;bell;wait:600;$Y plain;wait:700;wins:open, konsole out of the history, one;js:closeColumn();wait:600;wins:closed;leave"
 wait;;
scr)
 OUTS=2 one scr3 "js:setMode(true);$E @panel2screen;wait:2000;$PL[1].setMode(true);$PL[1].openColumn(false,false);wait:900;$G second open;sh:kscreen-doctor output.2.disable 2>&1 | tail -1;wait:2500;$S2 $O/scr3-a.png;$G unplugged, 1920;$PL.map(p=>p.columnShown);bell;wait:900;$S2 $O/scr3-b.png;$G and bell, 1520;$PL.map(p=>p.columnShown);bell;wait:600;$G bell again;$Y plain;wait:500;wins:one popup;sh:kscreen-doctor output.2.enable 2>&1 | tail -1;wait:3500;$G on again;$PL.map(p=>p.columnShown);leave"
 OUTS=2 one scr4 "js:setMode(true);bell;wait:900;sh:python3 $B/kw.py @full;wait:900;js:columnCovered;sh:python3 $B/kw.py @dolphin2;wait:900;$G full on one, active on two;js:columnCovered;$Y crit;wait:900;wins:critical, one popup;$S2 $O/scr4.png;sh:python3 $B/kw.py @unfull;wait:900;js:columnCovered;leave"
 wait;;
scr2)
 OUTS=2 one scr1 "$E @panel2screen;wait:2000;$PL[1].openColumn(false,false);wait:900;$G second open, over;sh:kscreen-doctor output.2.disable 2>&1 | tail -1;wait:2500;$G second off;$PL.map(p=>p.columnShown);$Y timer;wait:700;wins:after unplug, one popup;sh:kscreen-doctor output.2.enable 2>&1 | tail -1;wait:3000;$G on again, closed;$PL.map(p=>p.columnShown);leave"
 one space3 "$E @autohide;wait:2500;js:openColumn(false,false);wait:1200;$G over, hidden panel, 1080;screen:$O/autohide-1.png;js:setMode(true);wait:1200;$G reserve, 1080;screen:$O/autohide-2.png;js:closeColumn();$E @dodge;wait:1500;js:openColumn(false,false);wait:1200;screen:$O/dodge.png;$G dodge;leave"
 wait;;
dnd)
 one dnd3 "bell;wait:500;$DN;wait:300;$Y plain;wait:500;js:closeColumn();wait:500;js:unreadCount;$DN;wait:1000;wins:seen in the column, no summary;js:unreadCount;$DN;wait:300;$Y plain;wait:500;$DN;wait:900;wins:not seen, one summary;leave"
 one dnd "$DN;wait:400;$Y plain chat;wait:700;wins:dnd none;js:unreadCount;$Y crit;wait:700;wins:dnd critical;bell;wait:700;$Y timer;wait:700;$DN;wait:900;wins:dnd off with column open, none;js:closeColumn();wait:900;wins:closed, dnd off;leave"
 wait;;
trap)
 SCHEME=Dark one trap "wait:3000;bell;wait:600;js:content.item.keep();wait:400;key:Tab;key:Tab;key:Tab;focus;key:Esc;wait:400;focus;isopen;key:Space;wait:500;js:JSON.stringify(Notifications.NgHistory.rules);key:Tab;focus;in:move 1851 30 click;wait:60;in:move 1851 30 click;wait:700;isopen;js:Plasmoid.configuration.reserve;in:move 1889 30 click;wait:600;isopen;leave"
 GS= WINS='org.kde.dolphin "Finestra piccola|active"' SCHEME=Dark one resk "js:Plasmoid.globalShortcut = 'Meta+N';js:setMode(true);$Y crit chat > /dev/null 2>&1;wait:300;bell;wait:500;focus;in:move 900 560 click;wait:500;focus;in:down 125 key 49 up 125;wait:700;isopen;focus;$G after meta n;in:down 125 key 49 up 125;wait:700;isopen;in:down 125 key 49 up 125;wait:700;isopen;focus;screen:$O/resk.png;key:Down;screen:$O/resk2.png;js:setMode(false);wait:400;in:down 125 key 49 up 125;wait:600;isopen;leave"
 wait;;
look1)
 FONT="Noto Sans,14" SCHEME=Dark one f14 "$S;wait:7000;bell;wait:900;$G open;screen:$O/f14.png;wheel:-600;wait:500;screen:$O/f14-2.png;leave"
 FONT="Noto Sans,18" SCHEME=Light one f18 "$S;wait:7000;bell;wait:900;$G open;screen:$O/f18.png;js:setMode(true);wait:900;screen:$O/f18-r.png;leave"
 wait;;
look2)
 PAPER=$B/art/tram.jpg SCHEME=Dark one maDark "$Y long many inotify chat battery disk updates shot doc gone > /dev/null 2>&1;$S;wait:9000;bell;wait:900;screen:$O/maDark.png;leave"
 SCHEME=Dark one lin "$Y many timer long > /dev/null 2>&1;wait:7000;bell;wait:900;screen:$O/lin-1.png;texts;key:Up;focus;key:Tab;focus;in:move 1650 151 click;wait:500;screen:$O/lin-2.png;in:move 1888 960;wait:900;screen:$O/lin-3.png;leave"
 wait;;
sc)
 SIZE=1920x1200 SCHEME=Dark one sc15 "sh:kscreen-doctor output.1.scale.1.5 2>&1 | tail -2;wait:1500;js:[Screen.devicePixelRatio,column.ratio];$S;wait:6000;bell;wait:900;js:Notifications.NgLook.ratio;$G open;screen:$O/sc15.png;leave"
 SCHEME=Dark one setd "js:Plasmoid.internalAction('configure').trigger();wait:3000;screen:$O/setd.png;in:move 1187 400 click;wait:400;screen:$O/setd-2.png;in:move 1227 824 click;wait:500;js:Plasmoid.configuration.reserve;leave"
 wait;;
tip)
 SCHEME=Light one tip "$Y plain chat;wait:7500;in:move 1789 1047;in:move 1790 1046;wait:1800;wins:tooltip;screen:$O/tip.png@1300,800,620,280;js:Notifications.Globals.toggleDoNotDisturbMode();in:move 1700 700;wait:3500;in:move 1788 1047;in:move 1790 1046;wait:1800;wins:tooltip again;screen:$O/tip-2.png@1300,800,620,280;leave"
 PAGE=dark SCHEME=Light one grey "$S;wait:7000;screen:$O/ring.png@1600,1010,320,70;bell;wait:900;screen:$O/grey.png;leave"
 wait;;
esac
