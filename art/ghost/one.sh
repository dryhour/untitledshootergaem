# One Blender job at a time, after the other sessions': waits until fewer than two others are running.  one.sh file.blend|- script.py args...
cd "$(dirname "$0")"; while [ $(pgrep -x Blender | wc -l) -ge 2 ]; do sleep 3; done
f=$1; s=$2; shift 2; [ "$f" = "-" ] && f=""
nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b $f --factory-startup -t 1 --python $s -- "$@" 2>&1 | grep -E "REC|FIT|EXP|LITE|MOUTH|HOLES|BAKED|DIM|PORTRAIT|Error|error|line [0-9]"
