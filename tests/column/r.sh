#!/bin/bash
# r.sh NAME STEPS     PRE2, SCHEME, PANEL, SIZE, SCALE, WINS, PATCHED=1 (his patched tray), NOAPPLET=1 (ours not in the panel), FLOAT=0
cd /home/daniele/ngwork/colonna/bench
export APPLY=1 SIZE=${SIZE:-1920x1080} CLOCK_PT=11
SO=/home/daniele/ngwork/colonna/b/bin/plasma/applets/org.morzilla.ngnotify.so
export PRE='A=$HOME/.local/lib/ng-notif/plugins/plasma/applets; mkdir -p $A; cp '$SO' $A/; '
[ -n "$PATCHED" ] && PRE="$PRE"'cp -L $R/ngwork/notify-bench/plugins/plasma/applets/*.so $A/; '
[ -n "$FLOAT" ] && PRE="$PRE"'sed -i "s/^floating=.*/floating='$FLOAT'/" $HOME/.config/plasmashellrc; '
[ -n "$MODE" ] && PRE="$PRE"'printf "\n[Containments][2][Applets][30][Configuration][General]\nreserve=true\n%s\n" "'$( [ "$MODE" = open ] && echo open=true)'" >> $HOME/.config/plasma-org.kde.plasma.desktop-appletsrc; '
export PRE="$PRE$PRE2"
LIMIT=${LIMIT:-60} RAW=1 TAIL=400 bash run.sh "$2" > out/$1.txt 2>&1
grep -aE "^THE REAL|NOT FOUND|ngnotify.*(Error|undefined|rror:|loop|arn|not |annot)|^said|Traceback|ended|^bell|^column|^the column|^  win |^wins|^js|GEO|^focus|^\\$|longest|stock|NO BELL" out/$1.txt | cut -c1-240 | head -${SHOW:-60}
