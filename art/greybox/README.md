# Greybox (working name)

A plain grey map with no theme yet, on the user's picture (`layout_from_user.png`). In the game place it is `ReplicatedStorage.Assets.Maps.Greybox`.

- `layout.py`: the picture traced into shapes. `build.py` turns it into `build.luau` (run that in Edit) and draws `check.png`, the plan by
  height over the picture. It works out the walls from where people walk. A rebuild replaces the whole map: bring changes made by hand in Studio over first.
- 0.6 studs to a unit (the picture as if 1165 wide), middle at x 2500, z -310. 280 parts.

## Heights (studs over the lowest floor)
Defender spawn, their hall and B Link 6; A Link, CT Mid, B Connector, A Main's far side and A site 3 (its plant area 4); Heaven 10; the ledge at the
right of B 4; B Main 3 with a slope down to each end; mid, A Short, B site and the attackers 0. Ledges in mid 3.6. A jump is 4.
Heaven was 13 first: too far down for the bots' pathfinding, so they went round by mid.

## Read into the picture
- Top = defenders. Blue = pillars as tall as the walls. Red = short walls: hidden when crouched, shot over when standing. Dark grey in mid and A Main = walls.
- The black dashes at the bottom left are a fifth attacker opening, so a barrier stands there.
- BREAKABLE is in `Cover`, where the game lets grenades and bullets break things: 11 high, solid wall over it.
- Added: two defender barriers (Vent to A Short, B Connector to mid), or defenders could walk into mid in the buy phase; the ramp up to the ledge at B.
- The letter "A" is on the strip under the pillar, as bots walk to its middle; the rest of the area is parts called `Site`, where the bomb can be planted too.

## Checked in Studio (not played)
Attackers to A 269 studs, to B 295; defenders to B 230, to A 290 by Heaven, 217 with the wall broken. Nobody gets out of their side in the buy
phase, and there is nowhere to get stuck. Longest line of sight 338 studs, from A Link through CT Mid and B Connector to the ledge at B.
`Shared/MapPools`: not in `match`; `practice` takes any map, so it can come up there. `Shared/MapViews` has no picture of it.
