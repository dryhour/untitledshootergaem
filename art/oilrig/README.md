# Oilrig

An oil rig in the middle of the ocean, in a storm, on the user's layout (`layout_from_user.png`; first a plain grey box). In the game place
it is `ReplicatedStorage.Assets.Maps.Oilrig`, middle at (2500, 0, -310), 0.6 studs to a unit of the picture.

- `layout.py`: the picture traced into shapes. `build.py` turns it into `build.luau` (run that in Edit) and draws `check.png`, the plan by
  height over the picture. A rebuild replaces the whole map, so bring over changes made by hand in Studio first, and run `look/install.luau` again after it.
- `look/tex.py` paints the textures (`textures.json`: their asset ids; the pictures stay out of git), `look/rig.py` models the rig in Blender,
  `look/export.py` writes `art/towers/roblox/rig.glb`, `look/look.py` takes quick pictures, `look/install.luau` puts the uploaded model over the solid parts.
  Materials: `MaterialService["Oil Rig"]`.

- `sea/`: the sea. `sea/tex.py` paints it, `sea/sea.py` models it in Blender, `sea/install.luau` puts it under the rig, in place of the sea in the rig's own
  model: run it after `look/install.luau`, which brings that one back. Asset 104028939012328, 2,048 triangles.

The model is asset 137899474440793 (uploaded to the group; a personal account as creator is refused). About 82,000 triangles with the sea, 536 parts with the solid ones
(Nuked Town has 724), 46 lamps without shadows. The sea is one sheet; the storm lays it
four times side by side and slides it with its waves (`StormController`): 8,192 triangles.
`overview.jpg` is the map in Studio in the storm's light.

## Heights (studs over the lowest floor)
Defender spawn, their hall and B Link 6; A Link, CT Mid, B Connector, A Main's far side and A site 3 (its plant area 4); Heaven 10; the ledge at the
right of B 4; B Main 3 with a slope down to each end; mid, A Short, B site and the attackers 0. Ledges in mid 3.6. A jump is 4. Zipline platforms -15, the sea -58.

## Asked for
- Short walls 7 high (hidden standing) and breakable. Breakable walls besides the drawn one: A Link to A site, A Short to Mid, B Link to B Connector.
- Two ziplines under the map, one each way between A Main and B Main, for attackers (`Shared/ZiplineRules`, `ZiplineService`, `ZiplineController`).
  Cables are parts From and To in `Ziplines/<name>`. Between the platforms there is only the sea (asked for): letting go works
  only over a floor, whoever falls below `SeaLevel` drowns (`FallService`), and a bomb that falls in comes back at the attackers' start.
- Pockets: closed rooms round both ends, entered round a corner, so nobody in Main sees who gets on or off.
- The storm is `StormController`: any map with the attributes `Weather = "Storm"` and `Middle` gets it.

## Read into the picture
- Top = defenders. Blue = pillars as tall as the walls. Dark grey in mid and A Main = walls.
- The black dashes at the bottom left are a fifth attacker opening, so a barrier stands there.
- Added: two defender barriers (Vent to A Short, B Connector to mid), the ramp up to the ledge at B, and low outer walls that show the sea
  (`RoofBarriers.Edge` keeps people in; bullets pass).

## Checked in Studio (not played)
All routes walkable: attackers to A 267 studs, B 292, zipline A 286, zipline B 310; defenders to A 288, B 233. With the buy phase walls up nobody reaches mid or a
zipline. Cables 382 and 389 studs, clear of obstacles. Of 4771 places to stand, a rider at an end is seen only from right outside the pocket's own way in.
`Shared/MapPools`: not in `match`; `practice` takes any map. `Shared/MapViews` has no picture of it.
