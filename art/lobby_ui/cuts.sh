#!/bin/sh
# every agent alone:  sh cuts.sh look|full workdir height samples [names]
cd "$(dirname "$0")"; K=$1 D=$2 H=$3 N=$4; shift 4; B=/Applications/Blender.app/Contents/MacOS/Blender; mkdir -p "$D"
export NOFX=1 NOFIRE=1 NOSMOKE=1 NODUST=1 NOWAVE=1 NORAIN=1 NOMIST=1 NOFRONT=1
for a in ${@:-sailor ghost ace graverobber jumper pigeon reaper recruit zemlya}; do
  M=../towers/towers.blend; [ $a = sailor ] && M=../oilrig/look/rig.blend; [ $a = reaper ] && M=../../.claude/worktrees/skyline-map-7eb37f/art/skyline/look/town.blend
  A=$(echo $a | awk '{print toupper(substr($0,1,1)) substr($0,2)}'); X=; [ $a = sailor ] && X=WaterDrone,Propeller
  KEEPS=$X nice -n 19 sh ../thumbnail/turn.sh $K sh -c "$B -b $M -t 2 --python cut.py -- $a $A $D/$a.png $H $N" 2>&1 | grep -iE "KEPT|error|Trace|line [0-9]|Saved|Time: .*S" | sed "s/^/$a: /"
done
