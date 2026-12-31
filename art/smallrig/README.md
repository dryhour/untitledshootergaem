# The small Oilrig (Quickplay)

`ServerStorage.SmallMaps.Oilrig` in the game place: the storm rig rebuilt on about the ground of the small Nuked Town. Nothing is scaled: every piece has the big map's size, there are only shorter halls and fewer rooms. It stands where the big one stands (middle 2500, -310), so the storm, the sea and the map pictures fit.

| | small | big |
|---|---|---|
| whole floor with its walls | 270 x 295 studs | |
| spawn to spawn | 240 | |
| attackers walk to A / B / mid | 236 / 201 / 118 | |
| defenders walk to A / B / mid | 156 / 167 / 172 | |
| parts | 452 | 537 |
| triangles of the look | 60,510 in 127 meshes | about 82,000 in 149 |

Left out: the Vent room, the long way round A Main, A Link's own hall, the corridor from mid to the B connector, half of B Main, and the walkways out over the sea. B's alcove is a raised ledge inside the site. The ziplines are there, with shorter cables (both under the map, between the pockets beside A Main and B Main).

## Files
- `layout.py`: the plan, in the same lists and units as `art/oilrig/layout.py` (0.6 studs a unit).
- `build.py`: runs the big map's own builder over it with substitutions; writes `build.luau` (the solid map), `look/fronts.json`, `look/rows.json` and `check.png`.
- `look/rig.py`: the big rig's own model builder with substitutions; writes `rig.blend` and `lamps.json`. `look/export.py` writes `rig.glb`.
- `look/install.luau`: puts the uploaded model (82611853740869, owned by the group) over the solid map. Textures are copied from the big map's pieces.
- `look/look.py`: quick pictures. `look/flicker.py`: finds faces that lie in one plane.
- `pictures/`: from Studio, without the storm (its light is only made while playing).

## To build it again
1. `python3 build.py`, then in `look/`: `blender -b -t 2 -P rig.py` and `blender -b rig.blend -t 2 -P export.py`.
2. Upload `rig.glb` as a Model with the group as creator, put its id in `install.luau`.
3. In Studio's Edit mode run `build.luau`, then `look/install.luau`. The big Oilrig must be in `Assets.Maps`: textures, sea, barriers and signs are copied from it.

A changed layout needs its PVS (`Oilrig Small`) made again.
