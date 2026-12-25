# art/icons/Graverobber.png:  OUT=dir sh portrait.sh [size] [samples] [out.png]
cd "$(dirname "$0")"; O=${OUT:?set OUT}
nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup work.blend -t 1 --python portrait.py -- ${1:-1024} ${2:-64} 1 $O/Graverobber_raw.png gaze=9 z=5.80 dist=1.03 matte=.6 key=36 fill=16 exp=.0 2>&1 | grep -E "PORTRAIT|Error|error|line [0-9]"
python3 ../icons/frame.py $O/Graverobber_raw.png ${3:-../icons/Graverobber.png}
