#!/bin/sh
# Draws the currency pictures: sh coins.sh <size> <samples> <out folder> [names]. Run it through ../thumbnail/turn.sh.
D=$(cd "$(dirname "$0")" && pwd); size=$1; samples=$2; out=$3; shift 3
for name in ${@:-coin two stack stacks bag}; do
	/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python "$D/coins.py" -- $name $size $samples "$out/$name.png" 2>&1 | grep -E "Error|error|line |Saved" 
done
