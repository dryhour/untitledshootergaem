#!/bin/sh
# Reaper's operator picture:  TOWN=.../art/skyline/look/town.blend sh op_reaper.sh workdir width samples   ->  workdir/op_reaper.png      (about two minutes for the smoke the first time; THREADS, and what op_reaper.py and cloud.py read, from the environment)
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; NAME=${NAME:-op_reaper}; TOWN=${TOWN:-../../.claude/worktrees/skyline-map-7eb37f/art/skyline/look/town.blend}; export CLOUD=${CLOUD:-$D/cloud.npz} FRONT=${FRONT:-$D/front.npz}
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|FLOOR\|through\|nearest\|cost\|^AT\|Time: [0-9:.]* (S"; }
[ -f "$CLOUD" ] || CELL=.036 OMP_NUM_THREADS=2 nice -n 19 python3 cloud.py "$CLOUD"
[ -f "$FRONT" ] || SIZE=6,2.6,2.2 AIR=.055 CELL=.022 SEED=3 THICK=6 SECS=3 WIND=-.25 LIFT=.35 DT=.05 JETS="-2.3,.2,.1,.42,.9,-.2;-1.3,.0,.1,.34,.6,-.2;-.3,.5,.1,.30,.4,.1;1.1,.1,.1,.34,.6,.2;2.2,.2,.1,.42,.9,.2" OMP_NUM_THREADS=2 nice -n 19 python3 cloud.py "$FRONT"
nice -n 19 $B -b "$TOWN" -t ${THREADS:-4} --python op_reaper.py -- "$D/$NAME.exr" ${2:-1920} ${3:-48} 2>&1 | q
nice -n 19 $B -b --factory-startup -t 2 --python clean.py -- "$D/$NAME.exr" "$D/$NAME.png" ${GRADE:-clear nofire nobeam punch vivid} 2>&1 | q
true
