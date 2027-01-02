#!/bin/sh
# Draws the locked gun's chain and padlock and the weapon key: sh unlock.sh <samples> <out folder> [names]. Run it through
# ../thumbnail/turn.sh. What is in the menu (Components/Menu/Pictures) was made with 64 samples.
D=$(cd "$(dirname "$0")" && pwd); samples=$1; out=$2; shift 2
for name in ${@:-chain lock body shackle key upright}; do
	case $name in chain) size=1024;; upright) size=256;; *) size=512;; esac
	/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python "$D/unlock.py" -- $name ${SIZE:-$size} $samples "$out/$name.png" 2>&1 | grep -E "Error|error|line |Saved"
done
