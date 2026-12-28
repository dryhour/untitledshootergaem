#!/bin/sh
# Pigeon's operator picture:  sh op_pigeon.sh workdir width samples   ->  workdir/op_pigeon.png      (THREADS, and what op_pigeon.py reads, from the environment; workdir holds the blasts, see crackers.py)
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; NAME=${NAME:-op_pigeon}; export BLASTS=${BLASTS:-$D}
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|FLOOR\|through\|nearest\|cost\|moved\|bones\|^AT\|Time: [0-9:.]* (S"; }
# her detailed head with eyelids: the agents' lid tool, on her detailed body instead of the light one the game has
[ -f "$BLASTS/Pigeon_Head.fbx" ] || $B -b --factory-startup -t 2 --python-expr "f='$PWD/../agents/lids.py'; s=open(f).read(); a='pigeon/out/Pigeon_Lite.fbx'; assert a in s; exec(compile(s.replace(a,'pigeon/out/Pigeon_Game.fbx'),f,'exec'),{'__name__':'__main__','__file__':f})" -- "$BLASTS" Pigeon 2>&1 | grep -i "error\|Trace\|line [0-9]\|shut\|Pigeon"
# the blasts: five lots of gas (crackers.py), nine moments of them torn into flame; made once, some ten minutes on two cores
export TORN=.7,.7,.62,.16
gas() { [ -f "$BLASTS/$1.npz" ] || nice -n 19 python3 crackers.py "$BLASTS/$1.npz" $2 $3 $4; }
torn() { [ -f "$BLASTS/t_$1_$2.npz" ] || nice -n 19 python3 crackers.py torn "$BLASTS/$1.npz" $2 "$BLASTS/t_$1_$2.npz" $3 $4 .78; }
if [ -z "$NOFX" ]; then
    ( gas b1 11 1.5 6,12,20,32; gas h4 5 2 15; torn h4 15 4 416; torn b1 12 7 288; torn b1 20 8 288; TORN=.9,1.0,1,.1 torn b1 32 12 240 ) &
    ( gas b2 23 1.5 6,12,20,32; gas b3 37 1.5 6,12,20,32; gas h3 37 2 20; torn h3 20 5 416; torn b2 12 6 288; torn b2 20 9 288; torn b3 12 10 288; TORN=.9,1.0,1,.1 torn b3 32 11 240 ) & wait
fi
# the blasts as the eye sees them: Blender says where they are, crackers.py draws them (kept as blasts_<width>.npy; NEW=1 draws them again)
RAW=$BLASTS/blasts_${2:-1920}.npy
if [ -z "$NOFX$LAYER" ]; then
    if [ -n "$NEW" ] || [ ! -f "${RAW%.npy}_balls.npy" ]; then PLAN="$BLASTS/plan.json" $B -b ../towers/towers.blend -t 2 --python op_pigeon.py -- x 1920 1 2>&1 | grep -i "error\|Trace\|line [0-9]"; nice -n 19 python3 crackers.py view "$BLASTS/plan.json" "$RAW" ${2:-1920}; fi
    export LAYER=$BLASTS/burn_${2:-1920}.npy; nice -n 19 python3 crackers.py burn "$RAW" "$LAYER"      # hot hearts, dark rims
fi
[ -n "$ONLY" ] && exit
nice -n 19 $B -b ../towers/towers.blend -t ${THREADS:-4} --python op_pigeon.py -- "$D/$NAME.exr" ${2:-1920} ${3:-64} 2>&1 | q
nice -n 19 $B -b --factory-startup -t 2 --python grade.py -- "$D/$NAME.exr" "$D/$NAME.png" ${GRADE:-clear nofire nobeam punch vivid} 2>&1 | q
true
