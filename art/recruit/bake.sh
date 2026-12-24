# The four maps, one after the other:  bake.sh size color-samples
cd "$(dirname "$0")"; Z=${1:-2048}; N=${2:-8}
./one.sh recruit.blend bake.py Color $Z $N 1; ./one.sh recruit.blend bake.py Normal $Z $N 1; ./one.sh recruit.blend bake.py Rough $((Z/2)) 4 1; ./one.sh recruit.blend bake.py Metal $((Z/2)) 2 1
mkdir -p tex/raw; for m in Color Normal Rough Metal; do cp tex/Recruit_$m.png tex/raw/; done; python3 fill.py   # no black between the islands, to bleed into the seams
