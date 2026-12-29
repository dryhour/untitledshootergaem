# art/agents: characters under 10,000 triangles, with a mouth

Works on a finished .blend like `art/pigeon/pigeon.blend`: object `Armature` with the shared skeleton, skinned meshes
`PlayerBase_*`, 1 Blender unit = 3.483333 studs, skin material called `Skin` (or `M_Skin`), final UVs in `UVMap`.
Run Blender as `nice -n 19 /Applications/Blender.app/Contents/MacOS/Blender -b x.blend --factory-startup -t 1 --python y.py -- args`.

## In your own build (new characters)

```python
import sys; sys.path.insert(0, ".../art/agents"); import mouth, lite
ao = bpy.data.objects["Armature"]; head = bpy.data.objects["PlayerBase_Head"]
skin, field = mouth.add(head, ao, cloth=("Mask",))      # 1. BEFORE lite. cloth: materials in the head mesh that lie on the jaw
mouth.follow(other_object, ("Scarf",), skin, field, ao)  #    (only if cloth in another mesh must follow the jaw)
for e in ("L", "R"): lite.eyes(bpy.data.objects["PlayerBase_Eye_" + e], ao)   # 2. eyeballs: front only
lite.run([o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("PlayerBase_")], 9700,   # 3. budget of all together
         weight=agents.weight, floors={"PlayerBase_Hands": 1560, "PlayerBase_Eye_L": 84, "PlayerBase_Eye_R": 84, "PlayerBase_Mouth": 9999},
         protect=("Patch", "Label"), slit_pairs=11, image="tex/X_Color.png")   # image: keeps colours right (needs the baked sheet)
```

* **When**: `mouth.add` needs the base man's or woman's face (any density, the crease between the lips must be there).
  Best run on the finished .blend, after baking; the light mesh keeps UVs, so sheets baked on the dense mesh fit it.
  If you bake afterwards instead, bake on the light mesh. Do not run `mouth.add` twice on one head.
* `mouth.add` adds bones `jaw`, `lip_l`, `lip_r` (children of `head`), slits the lips (vertex attribute `slit`: +k and -k are
  the two sides of one point; they lie exactly on each other at rest), writes the weights and makes the mesh
  `PlayerBase_Mouth` (184 triangles: bag, two rows of teeth, tongue) with its own UVs for the shared picture `Mouth.png`.
  **It needs no room on your sheet.** In Studio it is one more MeshPart with TextureID = the id in `ids.json` ("mouth_image").
* **Jaw**: axes like the head bone's. Blender: `ao.pose.bones["jaw"].rotation_euler.x = +15 degrees` opens. **In Roblox the sign is the other way round**: `jaw.Transform = CFrame.Angles(math.rad(-15), 0, 0)` (seen in Studio). 0 is shut, 15 is
  wide, 20 the limit. The mouth corners go half way by themselves. `lip_l`/`lip_r` only pull the corners (move, don't turn; up to about .03 studs).
* `lite.run` collapses edges onto vertices that are already there, so what is left has its old place, UV, normal and weights.
  `weight(material, object name, centre in studs, bones)`: a face is 130, plain gear 1 (see `agents.py`). It drops hidden
  faces inside the head's gear and small parts that hardly stand out (names in `protect` never). It prints the counts.
* Normals: the light mesh carries custom normals and a corner attribute `nrm` with the same. Anything that cuts the mesh with
  bmesh loses the former: call `lite.normals(o)` afterwards.
* Look: `python look_mouth.py -- out.png` (mouth shut and open, magenta = a gap; add the word `add` to run `mouth.add` first),
  `lite.tuck` draws neck skin in under a collar (before `lite.run`); `shots.py`, `compare.sh Name out.png [shots]` for painted pictures.

## The six agents

`agents.py` lists them; `make.py -- Name` writes `<folder>/<blend>_lite.blend` (a `fix_<name>.py` may add steps of its own);
`export_lite.py -- Name [triangles]` (pieces: 9700 Robot, 7657 Zemlya, 7367 Recruit, 7719 Sailor, 7768 Jumper, 7822 Pigeon; the cut adds the rest) writes `<folder>/out/<Name>_Lite.fbx` and `_LitePieces.fbx`; ids are in `ids.json`;
`store_lite.luau` puts them in Studio.

## Eyelids

`lids.py -- out Name [...] [look=folder]` takes the .fbx an agent's body came from and writes `out/<Name>_Head.fbx`: the same head with four more
bones under `head`: `lid_up_l`, `lid_lo_l`, `lid_up_r`, `lid_lo_r`, at the middle of each eye. It weights the lid skin that is already there, so nothing
is added (Reaper gets some 120 triangles round the eyes, Ace two shutter blades in each lens: 9820 in all). It says how much eyeball shows when shut: must be 0.
Shut in Roblox: `lid_up.Transform = CFrame.Angles(math.rad(-36), 0, 0)`, `lid_lo.Transform = CFrame.Angles(math.rad(14), 0, 0)`; half of it is half shut.
Use Transform: a bone's CFrame set before the body is first drawn is taken for its rest and does not show. `store_lids.luau` (ids in it) puts the heads in
PlayerBodies and tags `head` with `Blinks`; `Controllers/BlinkController.luau` does the blinking. Run it again after `store_lite.luau`, which knows no lids.
Reaper: after lids.py (and after `art/reaper/export.py`), run `art/reaper/dread.py` on the .fbx: it adds his front loc on the viewer's left.
New agent: add it to `SRC` in lids.py and `HEADS` in store_lids.luau.
