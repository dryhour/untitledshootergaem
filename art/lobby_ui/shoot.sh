#!/bin/sh
# pictures of the screens:  sh shoot.sh [names]   ->  screens/NN_name.png      (index.html?s=name shows one in a browser)
cd "$(dirname "$0")"; mkdir -p screens; T=$(mktemp -d); i=0; W="$*"
for n in home play queue found agents agent ability locker skins cases inside reward market sell career points friends settings; do i=$((i+1)); k=$(printf %02d $i)
  [ -n "$W" ] && case " $W " in *" $n "*) ;; *) continue;; esac
  echo "$k $n"; done | xargs -P 3 -L 1 sh -c '"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --hide-scrollbars --no-first-run --allow-file-access-from-files --user-data-dir='"$T"'/$1 --window-size=1920,1080 --force-device-scale-factor=1 --virtual-time-budget=9000 --screenshot="$PWD/screens/$0_$1.png" "file://$PWD/index.html?s=$1" >/dev/null 2>&1; ls "screens/$0_$1.png"'
rm -rf "$T"
python3 - <<'P'
import glob
from PIL import Image,ImageStat
bad=[f for f in sorted(glob.glob("screens/[0-9]*.png")) if ImageStat.Stat(Image.open(f).convert("L")).stddev[0]<8]
print("BLANK, take again:",bad) if bad else print("all drawn")
P
