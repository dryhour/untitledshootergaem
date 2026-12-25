# The two files for Roblox, and pictures of him bent every way and seen from close by:  check.sh outdir
cd "$(dirname "$0")"; ./one.sh reaper.blend export.py look $1; ./one.sh reaper.blend pose.py $1; ./one.sh reaper.blend near.py $1
