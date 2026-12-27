#!/bin/sh
# Several sessions render on one MacBook: this lets one full render and one preview run at a time, 2 threads each.
#   sh turn.sh look sh op_ace.sh workdir 1120 6        previews, crops, checks (keep under a minute)
#   sh turn.sh full sh op_ace.sh workdir 1920 40       the final render
K=$1; shift; L="/tmp/usg_thumbnail_turn_$K"
until mkdir "$L" 2>/dev/null; do P=$(cat "$L/pid" 2>/dev/null); if [ -n "$P" ] && ! kill -0 "$P" 2>/dev/null; then rm -f "$L/pid"; rmdir "$L" 2>/dev/null; else sleep 2; fi; done
echo $$ > "$L/pid"; trap 'rm -f "$L/pid"; rmdir "$L" 2>/dev/null' EXIT; trap 'exit 130' INT TERM
THREADS=2 "$@"
