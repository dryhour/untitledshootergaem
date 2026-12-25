# After build.py: the four maps, the light model, pictures of it:  finish.sh outdir
cd "$(dirname "$0")"; O=$1; ./bake.sh 2048 8; ./one.sh ghost.blend light.py; ./one.sh ghost_lite.blend view.py Ghost $O/L1.png front bust face headb; ./one.sh ghost_lite.blend view.py Ghost $O/L2.png run crouch hipb arm wide; echo DONE
