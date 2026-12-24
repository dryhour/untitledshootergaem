cd "$(dirname "$0")"; B="nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -t 3"; O=${OUT:-/private/tmp/claude-501/s/280969919863/scratchpad}
$B --python build.py -- $1 2>&1 | grep -E "ACE|FIT|Error|error|line [0-9]|Traceback"; $B --python look.py -- $O 2>&1 | grep -E "Error|line [0-9]"
