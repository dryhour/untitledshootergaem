#!/bin/sh
# Graverobber's operator picture:  sh op_graverobber.sh workdir width samples   ->  workdir/op_graverobber.png      (THREADS, and what op_graverobber.py reads, from the environment)
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; NAME=${NAME:-op_graverobber}; touch "$D/.go"
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|FLOOR\|through\|skull\|fingers\|pieces\|flying\|slabs\|clods\|ground\|^AT\|Time: [0-9:.]* (S"; }
nice -n 19 $B -b ../towers/towers.blend -t ${THREADS:-4} --python op_graverobber.py -- "$D/$NAME.exr" ${2:-1920} ${3:-64} 2>&1 | q
for E in "$D/$NAME".exr "$D/$NAME"_*.exr; do [ -n "$(find "$E" -newer "$D/.go" 2>/dev/null)" ] && nice -n 19 $B -b --factory-startup -t 2 --python grade.py -- "$E" "${E%.exr}.png" ${GRADE:-clear nofire nobeam punch vivid} 2>&1 | q; done
true
