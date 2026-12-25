# From nothing to painted pictures:  all.sh size samples outdir
set -o pipefail; cd "$(dirname "$0")"; rm -f ghost.blend; ./one.sh - build.py | grep -v "FIT\|by mat"; [ -f ghost.blend ] && ./bake.sh $1 $2 && ./sheet.sh $3; echo DONE
