#!/bin/sh
# Ace's operator picture:  sh op_ace.sh workdir width samples   ->  workdir/op_ace.png      (THREADS, and what op_ace.py reads, from the environment)
# The explosions are not in git; about 40 seconds each, and then torn into flame (the two lines below make that once per workdir):  BLAST=4.3,72,42,62,22,1.0 python3 blast.py blast_big.npz 144 17 3;  BLAST=4.6,85,50,34,18,.8 python3 blast.py blast_new.npz 144 13 8
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; NAME=${NAME:-op_ace}
[ -f "$D/torn_big.npz" ] || TEAR=.16,.58,1.4,15 nice -n 19 python3 tear.py blast_big.npz "$D/torn_big.npz" 1.5 7 2.2 2.3
[ -f "$D/torn_new.npz" ] || TEAR=.18,.6,1.3,18 nice -n 19 python3 tear.py blast_new.npz "$D/torn_new.npz" 1.3 1 2.4 2.1
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|FLOOR\|through\|nearest\|cost\|^AT\|Time: [0-9:.]* (S"; }
[ -n "$SKIP" ] || nice -n 19 $B -b ../towers/towers.blend -t ${THREADS:-4} --python op_ace.py -- "$D/$NAME.exr" ${2:-1920} ${3:-64} 2>&1 | q
[ -n "$ONLYVIEWS" ] || nice -n 19 $B -b --factory-startup -t 2 --python grade.py -- "$D/$NAME.exr" "$D/$NAME.png" ${GRADE:-clear nofire nobeam punch vivid} 2>&1 | q
# the fire brighter and with more contrast, all else as it was (whole pictures only; SKIP=1 does the grading and this again without rendering)
if [ -z "$ONLYVIEWS$CROP" ]; then b() { nice -n 19 $B -b --factory-startup -t 2 --python "$@" 2>&1 | q; }; F="$D/$NAME"; cp "$F.png" "${F}_soft.png"
  b hotfire.py -- "$F.exr" "${F}_hot.exr"; b grade.py -- "${F}_hot.exr" "${F}_hot.png" ${GRADE:-clear nofire nobeam punch vivid}; b hotfire.py -- back "${F}_soft.png" "${F}_hot.png" "${F}_hot_mask.npy" "$F.png"; fi
true
