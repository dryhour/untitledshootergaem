# The small La Vida (Quickplay)

The beach town built again on 290 x 286 studs, not scaled: crates, doors, walls, lanes and the houses' kit have the big map's sizes.
In the game place it is `ServerStorage.SmallMaps["La Vida"]` (attributes Small, MadeBy art/smallvida), where the big one stands
(x 1880, z -309.5), so weather and pictures go on fitting. Shared/SmallMaps puts it in the big one's place in Quickplay.

- Spawn to spawn 233 studs (363 on foot). Attackers walk 249 to A, 244 to B, 236 to mid; defenders 115, 172 and 131.
- What is left: A with the ramp up to the window, mid under the market's roof with the crates up to the platform, the street of
  umbrellas, the fort and its lane to B, the boardwalk, the beach for the attackers, the white hotel for the defenders.
- Longest view about 250 studs (A Back to B Lane, through the hotel court); neither spawn sees a site or the other spawn.
- 292,939 triangles in 323 drawn meshes, 565 parts in all (the big map: about 365,000, 379 and 594).
- The defenders' barriers stop at mid and at half of the platform. Buying places (`SpawnAreas`) lie inside both teams' barriers.
- `Ledges`: people (not shots) are stopped by stalls, barrels and boxes by the walls that come up to the hips, and by the tubs at
  the hotel. The big map lets people walk through those by the walls.

## Files
- `layout.py` the plan in the pixels of the user's picture (0.55 studs each); `plan.py [views]` checks it on paper: closed, covered by
  floor, walks, views, barriers.
- `solids.py` writes `parts.txt` (all solid parts) from it.
- `make.py` takes the big map's own scripts (`.claude/worktrees/skyline-map-7eb37f/art/skyline/look`, only read) and writes changed
  copies to `work/`; `run.sh build | check | flicker | export | shots <views>` runs them (2 threads, renders one at a time).
- `make_install.py` writes `install.luau` from `install.tpl.luau`, `parts.txt` and `work/props.json`; MODELS are the uploaded
  `work/town_1.glb` (134796078250830) and `town_2.glb` (70742196485629), in the group. Run it in Studio's Edit mode; safe to run again.
  It copies materials, crates, barriers and surfaces from the big map, so that one has to be in Assets.Maps.
- After a change: `python3 plan.py`, `solids.py`, `make.py`, `run.sh build`, `check`, `flicker`, `export`, upload, `make_install.py`, install.
