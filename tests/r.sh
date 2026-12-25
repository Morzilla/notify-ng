#!/bin/bash
# r.sh NAME STEPS
cd /home/daniele/ngwork/notify-bench
export APPLY=1 SIZE=1920x1080 CLOCK_PT=11
export PRE='mkdir -p $HOME/.local/lib/ng-notif/plugins/plasma/applets; cp -L /home/daniele/ngwork/notify-bench/plugins/plasma/applets/*.so $HOME/.local/lib/ng-notif/plugins/plasma/applets/;'"$PRE2"
LIMIT=${LIMIT:-60} RAW=1 bash run.sh "$2" > out/$1.txt 2>&1
grep -aE "^THE REAL|NOT FOUND|notifications?/.*(Error|undefined|rror:|loop)|/ng/|ng-notifyd|^said|Traceback|ended|asked" out/$1.txt | grep -v 'inhibitions\|display ids' | sort | uniq -c | cut -c1-260 | head -${SHOW:-25}
