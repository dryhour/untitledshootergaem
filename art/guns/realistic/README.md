# Realistic guns

Upgrading the low-poly guns to 5,000-6,000 triangles each (6,000 is the limit), every part still its own mesh with the old name, box and place.

- `INVENTORY.md`: what every gun is made of, what moves, what comes off.
- The old meshes belong to another account, so Studio does not hand out their data. They are measured with raycasts (`unpack.py`, `outline.py`, `depth.py`, `oldview.py`) and modelled again (`kit.py`, `m4.py`).
- `run.py` builds and counts, `check.py` compares outlines and boxes with the old gun, `motion.py` moves bolt, handle and magazine, `shot.py` takes pictures, `export.py` writes the FBX. `card.py` draws the wrap test card.

## Klobb M4-A1 TACTICAL (draft, not in Studio, nothing uploaded)

| Check | Result |
|---|---|
| Triangles | 5,981 with its iron sights, limit 6,000 |
| Box and place of each part | set equal to the old part's; the barrel is a little wider, being round instead of six-sided |
| Outline | 91-92% of the area shared with the old one's measurements, which fill in hollows and so are rough |
| Bolt, charging handle, magazine | separate meshes, moved in Blender by GunBuilder's distances; the magazine is clear after .48 studs. Not tried in the game |
| Sights | rear sight and optics are separate. Optics not tried on it yet |
| UVs | 0.1% or less of any part's area stretched. One picture runs on across parts and reads the right way round on both sides (Blender) |
| Illustrated wraps | NOT right yet: on the test card the drawn face falls mostly above and below the gun, only its edge shows. The picture needs placing on the receiver and stock (offset and scale), once we know how Roblox maps wraps |
| Wraps in Roblox | NOT tested |
| Scrolling skins | NOT tested. Decal has UVOffset, UVScale and its own colour, normal, roughness, metalness and glow maps; MaterialVariant and SurfaceAppearance, which wraps use now, have no offset |

A new mesh has a new id, so these have to change with it: `WeaponModels` (skins know parts by mesh id), and `GunModels` and `ReloadHolds` for the guns where they name a mesh by number.
