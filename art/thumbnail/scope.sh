#!/bin/sh
# The scope thumbnail, both versions:  sh scope.sh workdir width samples   ->  scope.png, scope_highlight.png in workdir
cd "$(dirname "$0")"; D=$1; W=${2:-1920}; N=${3:-64}; B=${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}; R="nice -n 19 $B -b ../oilrig/look/rig.blend"; F="nice -n 19 $B -b --factory-startup -t 2 --python"; BOX=.32,.72,.22,.92; mkdir -p "$D"
q() { grep -i "error\|Trace\|line [0-9]\|miss\|LENS box\|SIGHT\|Time: [0-9:.]* (S" | grep -v "^Fra"; }
$R -t 4 --python scope.py -- lens "$D" $((W/2)) $N 2>&1 | q
( LENS=plain $R -t 2 --python scope.py -- main "$D" $W $N 2>&1 | q ) & ( LENS=red CROP=$BOX $R -t 2 --python scope.py -- main "$D" $W $N 2>&1 | q ) & wait
$F lensart.py -- "$D/" $BOX 2>&1 | q
AT=".51339 .42334"      # where scope.py printed SIGHT
{ $F grade.py -- "$D/main_plain.exr" "$D/scope.png" nofire 2>&1 | q; $F lensart.py -- holo "$D/scope.png" "$D/scope.png" $AT 2>&1 | q; } & { $F grade.py -- "$D/red_whole.exr" "$D/scope_highlight.png" nofire 2>&1 | q; $F lensart.py -- holo "$D/scope_highlight.png" "$D/scope_highlight.png" $AT 2>&1 | q; } & wait
