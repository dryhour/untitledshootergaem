#!/bin/sh
# run.sh build | check | flicker | export | shots <views> [samples] [WxH] : the Blender steps, gently (2 threads, low priority); make.py comes first
cd "$(dirname "$0")/work"; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender"
case $1 in
 build) rm -f town.blend; $B -b -t 2 -P town.py > build.log 2>&1; grep -E "TRIS|THINGS|Error|Trace|line|^\{|LOOSE|BLOCKED|LEFT" build.log; test -f town.blend;;
 check) $B -b town.blend -t 2 -P check_look.py 2>&1 | grep -v "^Blender\|^$\|^Read";;
 flicker) $B -b town.blend -t 2 -P check_flicker.py 2>&1 | grep -v "^Blender\|^$\|^Read";;
 export) $B -b town.blend -t 2 -P export.py 2>&1 | grep -E "SIZE|EXP |Error";;
 shots) sh ../../thumbnail/turn.sh look $B -b town.blend -t 2 -P look.py -- "$2" "${3:-6}" "${4:-800x450}" 2>&1 | grep -iE "error|trace";;
esac
