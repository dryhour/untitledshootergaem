# Bakes the normal, roughness and metalness maps of characters again (not the colour).  maps.sh size threads folder:blend:Name...
cd "$(dirname "$0")/.."; Z=$1; T=$2; shift 2
for n in "$@"; do IFS=: read d f N <<< "$n"
  for k in Normal Rough Metal; do z=$Z; [ $k = Normal ] || z=$((Z/2))
    nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b $d/$f.blend --factory-startup -t $T --python $d/bake.py -- $k $z 8 $T 2>&1 | grep -E "BAKED|Error|line [0-9]"
  done; python3 character/fillmaps.py $d $N; echo "$d $(date +%T)"
done
