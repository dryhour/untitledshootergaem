#!/bin/sh
# The AK thumbnail on La Vida:  TOWN=.../art/skyline/look/town.blend sh cover.sh workdir width samples   ->  workdir/cover.png
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"; TOWN=${TOWN:-../skyline/look/town.blend}
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|GUN\|Time: [0-9:.]* (S"; }
nice -n 19 $B -b "$TOWN" -t 4 --python cover.py -- "$D/cover_raw.exr" ${2:-1920} ${3:-64} 2>&1 | q
nice -n 19 $B -b --factory-startup -t 4 --python grade.py -- "$D/cover_raw.exr" "$D/cover.png" day 2>&1 | q
