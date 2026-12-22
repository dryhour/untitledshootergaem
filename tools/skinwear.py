"""Makes the worn and damaged copies of the wraps' materials: the same material with a scratched NormalMap.

    python tools/skinwear.py            after adding a wrap to Shared/Skins: writes src/MaterialService/SkinWear.model.json,
                                        which Rojo puts in MaterialService in both places
    python tools/skinwear.py --images   draws the two normal maps into a folder "scratches" next to this file, to upload
                                        (needs numpy and Pillow)
"""
import json, math, re, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
SKINS = HERE.parent / "src/ReplicatedStorage/Shared/Skins.luau"
OUT = HERE.parent / "src/MaterialService/SkinWear.model.json"

# The uploaded normal maps; 0 = not uploaded yet, and then those skins look fine. The names are Skins.Conditions' Material.
NORMAL_MAPS = {"Worn": 98381772860772, "Damaged": 79995434577312}
# As the wraps in CaseSkins have them.
ROUGHNESS = "rbxassetid://89223304735688"
STUDS_PER_TILE = 2.19

SIZE = 1024
# how many scratches, and from and to: length, width and depth in pixels
SCRATCHES = {
    "Worn": (7, [(45, (80, 420), (2.5, 4), (3, 6)), (10, (200, 500), (4, 6), (6, 10))]),
    "Damaged": (11, [
        (90, (60, 420), (2.5, 4.5), (4, 8)),
        (40, (120, 520), (6, 10), (11, 20)),
        (12, (80, 300), (12, 18), (24, 40)),  # gouges
        (45, (6, 24), (7, 15), (12, 28)),  # chips
    ]),
}


def materials():
    text = SKINS.read_text(encoding="utf8")
    wraps = re.findall(r'^\t\[\d+\] = \{ Name = .*?Material = "(.+?)", Image = "(.+?)"(.*)$', text, re.M)
    children = []
    for condition, normal in NORMAL_MAPS.items():
        if not normal:
            print(f"{condition}: no normal map yet, left out")
            continue
        for material, image, rest in wraps:
            properties = {
                "BaseMaterial": "Metal",
                "ColorMap": image,
                "NormalMap": f"rbxassetid://{normal}",
                "RoughnessMap": ROUGHNESS,
                "StudsPerTile": STUDS_PER_TILE,
            }
            if "KnifeOnly = true" in rest:  # the case hardened ones
                properties["MetalnessMap"] = ROUGHNESS
            children.append({"name": f"{material} {condition}", "className": "MaterialVariant", "properties": properties})
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({"className": "Folder", "children": children}, indent="\t") + "\n", encoding="utf8")
    print(f"{len(children)} materials for {len(wraps)} wraps")


def images():
    import numpy as np
    from PIL import Image

    folder = HERE / "scratches"
    folder.mkdir(exist_ok=True)
    for name, (seed, groups) in SCRATCHES.items():
        random = np.random.default_rng(seed)
        height = np.zeros((SIZE, SIZE))
        for count, lengths, widths, depths in groups:
            for _ in range(count):
                x, y = random.random(2) * SIZE
                angle = random.normal(0.5, 0.75) if random.random() < 0.7 else random.random() * math.pi
                length = lengths[0] + (lengths[1] - lengths[0]) * random.random() ** 2
                bend = random.normal(0, 0.12)
                width = widths[0] + (widths[1] - widths[0]) * random.random()
                depth = depths[0] + (depths[1] - depths[0]) * random.random()
                steps, reach = max(2, int(length / 1.5)), int(width * 3) + 2
                down, across = np.mgrid[-reach : reach + 1, -reach : reach + 1]
                for i in range(steps):
                    t = i / (steps - 1)
                    fade = max(0, min(1, 4 * t, 4 * (1 - t))) ** 0.5  # shallower at its ends
                    ix, iy = int(x), int(y)
                    away = (across - (x - ix)) ** 2 + (down - (y - iy)) ** 2
                    at = ((down + iy) % SIZE, (across + ix) % SIZE)  # around the edges, so that it tiles
                    height[at] = np.minimum(height[at], -fade * depth * np.exp(-away / width**2))
                    turn = angle + bend * (t - 0.5) * 2
                    x += math.cos(turn) * length / steps
                    y += math.sin(turn) * length / steps
        right = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
        below = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
        normal = np.dstack([-right, below, np.ones_like(height)])  # green is up, as Roblox wants it
        normal /= np.linalg.norm(normal, axis=2, keepdims=True)
        path = folder / f"{name}.png"
        Image.fromarray(np.clip(np.round(127 + normal * 127.5), 0, 255).astype("uint8")).save(path)
        print(path)


if "--images" in sys.argv:
    images()
else:
    materials()
