cd "$(dirname "$0")"; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup"; O=${OUT:?set OUT}
$B -t 1 --python build.py -- "$@" 2>&1 | grep -E "GRV|MOUTH|FACE|FIT|Error|error|line [0-9]"
