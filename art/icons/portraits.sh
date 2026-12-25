# The four agents' pictures, two at a time and gently:  portraits.sh size samples outdir [names]
cd "$(dirname "$0")"; Z=$1; N=$2; O=$3; shift 3; W="${*:-Pigeon Zemlya Sailor Recruit}"
one(){ case $1 in
  Pigeon)  f=../pigeon/pigeon.blend;   k="gaze=9 z=5.80 dist=1.12 matte=.66 key=32 fill=10 exp=.0";;
  Zemlya)  f=../scanner/scanner.blend; k="gaze=9 matte=.6";;
  Sailor)  f=../water/sailor.blend;    k="";;
  Recruit) f=../recruit/recruit.blend; k="gaze=9";;
  Reaper)  f=../reaper/reaper.blend;   k="gaze=9 z=5.75 dist=1.08 matte=.60 key=60 fill=24 rim=.5 exp=.55";;
 esac
 nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup $f -t 2 --python portrait.py -- $Z $N 2 $O/$1_raw.png $k 2>&1 | grep -E "PORTRAIT|Error|error|line [0-9]"
 python3 frame.py $O/$1_raw.png $O/$1.png; }
set -- $W; while [ $# -gt 0 ]; do one $1 & [ -n "$2" ] && one $2 & wait; shift; [ $# -gt 0 ] && shift; done
