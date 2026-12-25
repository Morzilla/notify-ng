#!/bin/bash
cd /home/daniele/ngwork/notify-bench; O=$PWD/out; Y="sh:python3 $PWD/say.py"; T="wait:9000;click:Notifiche;wait:1500"
run(){ SCHEME=$2 bash r.sh $1-$2 "$3" > out/$1-$2.sum; }
run job Dark "$Y doc shot job wait16 jobend stay > /dev/null 2>&1 &;$T;screen:$O/job-Dark.png;texts;wait:9000;screen:$O/jobend-Dark.png;texts;leave" &
run many Dark "$Y long many disk stay > /dev/null 2>&1 &;wait:3000;$T;screen:$O/many-Dark.png;click:Altre 11;wait:400;click:Un titolo che non finisce mai e continua ancora oltre il bordo della colonna;wait:500;screen:$O/many2-Dark.png;texts;leave" &
run jobfail Light "$Y job wait4 jobfail wait0.5 stay > /dev/null 2>&1 &;$T;screen:$O/jobfail-Light.png;js:1;texts;leave" &
wait; for n in job-Dark many-Dark jobfail-Light; do echo "== $n"; cat out/$n.sum; done
python3 sheet.py out/sheet4.png job-Dark jobend-Dark many-Dark many2-Dark jobfail-Light
