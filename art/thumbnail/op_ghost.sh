#!/bin/sh
# Ghost's operator picture:  sh op_ghost.sh workdir width samples   ->  workdir/op_ghost.png (1920 40)      (THREADS, CELLS, and what op_ghost.py reads, from the environment)
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; NAME=${NAME:-op_ghost}; C=${CELLS:-72}; export SMOKE="$D/smoke_$C.npz"
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|FLOOR\|through\|^AT\|Time: [0-9:.]* (S"; }
[ "$SMOKE" -nt op_ghost_smoke.py ] || nice -n 19 python3 -W ignore op_ghost_smoke.py "$SMOKE" $C
nice -n 19 $B -b ../towers/towers.blend -t ${THREADS:-4} --python op_ghost.py -- "$D/$NAME.exr" ${2:-1920} ${3:-64} 2>&1 | q
nice -n 19 $B -b --factory-startup -t 2 --python grade_cold.py -- "$D/$NAME.exr" "$D/$NAME.png" ${GRADE:-clear nofire nobeam punch} 2>&1 | q
true
