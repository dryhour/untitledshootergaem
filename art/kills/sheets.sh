# sh art/kills/sheets.sh <work folder>: art/kills/out/KillSheet1..6.png from emblem.js (needs Chrome)
D=$(cd "$(dirname "$0")" && pwd); W=$1; mkdir -p "$W" "$D/out"
node "$D/sheets.js" "$W"
for i in 1 2 3 4 5 6; do "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --hide-scrollbars --default-background-color=00000000 --user-data-dir="$W/prof" --window-size=1024,1024 --screenshot="$W/sheet$i.png" "file://$W/sheet$i.svg" 2>/dev/null; done
python3 "$D/sheets.py" "$W" "$D/out"
