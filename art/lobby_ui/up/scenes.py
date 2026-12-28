# Cuts the operator pictures (art/thumbnail/op_<name>.png, 1920 x 1080) down to the agent for behind their page in the menu:
#   python3 scenes.py [folder to write to]
# Nobody but the agent may be in them. Look at each one at full size before it is uploaded (to the group); the ids go in
# Interface/Components/Menu/Pictures. scene_zemlya.jpg also had a scratch and a poster painted over, so it isn't made here.
import os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else HERE
BOX = {
    "jumper": (0, 75, 1100, 1080), "recruit": (400, 0, 1540, 1080), "sailor": (400, 0, 1580, 1080),
    "pigeon": (560, 0, 1740, 1080), "ace": (640, 0, 1820, 1080), "graverobber": (270, 0, 1450, 1080),
    "reaper": (400, 0, 1580, 1080), "ghost": (330, 0, 1510, 1080),
}  # zemlya was (760, 0, 1920, 1080)
for name, box in BOX.items():
    cut = Image.open(f"{HERE}/../../thumbnail/op_{name}.png").convert("RGB").crop(box)
    cut.resize((1024, round(1024 * cut.height / cut.width)), Image.LANCZOS).save(f"{OUT}/scene_{name}.jpg", quality=90)
