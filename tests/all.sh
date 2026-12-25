#!/bin/bash
# all.sh: the pictures of the main states, three sessions at a time
cd /home/daniele/ngwork/notify-bench; O=$PWD/out; Y="sh:python3 $PWD/say.py"
T="wait:9000;click:Notifiche;wait:1500"
run(){ SCHEME=$2 bash r.sh $1-$2 "$3" > out/$1-$2.sum; }
run full Dark "$Y inotify chat mail battery updates net timer shot doc job stay > /dev/null 2>&1 &;$T;screen:$O/full-Dark.png;texts;wheel:-600;wait:500;screen:$O/full2-Dark.png;leave" &
run full Light "$Y chat mail net timer shot gone job wait0.3 stay > /dev/null 2>&1 &;$T;screen:$O/full-Light.png;texts;leave" &
run eased Dark "$Y inotify wait1 withdraw wait1 stay > /dev/null 2>&1 &;$T;screen:$O/eased-Dark.png;texts;click:Aumenta il limite;wait:1500;screen:$O/solved-Dark.png;texts;leave" &
wait
run empty Light "$T;screen:$O/empty-Light.png;texts;leave" &
run many Dark "$Y many long disk stay > /dev/null 2>&1 &;$T;screen:$O/many-Dark.png;texts;leave" &
run reply Light "$Y chat stay > /dev/null 2>&1 &;$T;click:Rispondi a Marta;type:ciao;wait:300;screen:$O/reply-Light.png;key:Return;wait:800;screen:$O/replied-Light.png;click:Fino a;wait:700;screen:$O/dnd-Light.png;leave" &
wait; for f in out/*.sum; do echo "== $f"; cat $f; done
