# From nothing to painted pictures:  all.sh size samples outdir [nopaint]
cd "$(dirname "$0")"; ./one.sh - build.py $4 | grep -v "FIT\|bit" && python3 patches.py && ./bake.sh $1 $2 && ./sheet.sh $3 && ./one.sh reaper.blend swing.py
