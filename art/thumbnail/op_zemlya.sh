#!/bin/sh
# Zemlya's operator picture:  sh op_zemlya.sh workdir width samples   ->  workdir/op_zemlya.png      (THREADS, and what op_zemlya.py reads, from the environment)
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; NAME=${NAME:-op_zemlya}; export WAVEF="$D/wave.npz"
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|FLOOR\|through\|^AT\|Time: [0-9:.]* (S"; }
[ -f "$WAVEF" ] || python3 -W ignore wave.py "$WAVEF" >/dev/null
nice -n 19 $B -b ../towers/towers.blend -t ${THREADS:-4} --python op_zemlya.py -- "$D/$NAME.exr" ${2:-1920} ${3:-64} 2>&1 | q
nice -n 19 $B -b --factory-startup -t 2 --python grade.py -- "$D/$NAME.exr" "$D/${NAME}_plain.png" ${GRADE:-clear nofire nobeam punch vivid} 2>&1 | q
nice -n 19 $B -b --factory-startup -t 1 --python ping.py -- "$D/${NAME}_plain.png" "$D/${NAME}_mask.png" "$D/$NAME.png" 2>&1 | q
true
