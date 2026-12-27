#!/bin/sh
# The square icon:  sh icon.sh workdir width samples   ->  workdir/icon.png
cd "$(dirname "$0")"; D=$1; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; mkdir -p "$D"
q() { grep -v "^Fra" | grep -i "error\|Trace\|line [0-9]\|miss\|GUN\|Time: [0-9:.]* (S"; }
nice -n 19 $B -b --factory-startup -t ${THREADS:-4} --python icon.py -- "$D/icon_raw.exr" ${2:-1024} ${3:-96} 2>&1 | q
nice -n 19 $B -b --factory-startup -t ${THREADS:-4} --python grade.py -- "$D/icon_raw.exr" "$D/icon_plain.png" day clear 2>&1 | q
nice -n 19 $B -b --factory-startup -t 1 --python contrast.py -- "$D/icon_raw.exr" "$D/icon_plain.png" "$D/icon.png" ${CONTRAST:-1.2} 2>&1 | q
true
