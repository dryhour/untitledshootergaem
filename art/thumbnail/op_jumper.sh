#!/bin/sh
# Jumper's operator picture:  sh op_jumper.sh workdir width samples   ->  workdir/op_jumper.png      (THREADS, and what op_jumper.py reads, from the environment)
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; NAME=${NAME:-op_jumper}
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|FLOOR\|APART\|BARREL\|through\|nearest\|cost\|^AT\|Time: [0-9:.]* (S"; }
nice -n 19 $B -b ../towers/towers.blend -t ${THREADS:-4} --python op_jumper.py -- "$D/$NAME.exr" ${2:-1920} ${3:-64} 2>&1 | q
nice -n 19 $B -b --factory-startup -t 2 --python grade.py -- "$D/$NAME.exr" "$D/$NAME.png" ${GRADE:-clear nofire nobeam punch vivid} 2>&1 | q
