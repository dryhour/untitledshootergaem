# Realistic guns

Upgrading the low-poly guns to 5,000-6,000 triangles each (6,000 is the limit), every part still its own mesh with the old name, box and place.

- `INVENTORY.md`: what every gun is made of, what moves, what comes off.
- The old meshes belong to another account, so Studio does not hand out their data. They are measured with raycasts (`measure.luau` in Studio, no camera needed, then `unpack.py`, `outline.py`, `depth.py`, `oldview.py`) and modelled again (`kit.py`, `m4.py`).
- `run.py` builds and counts, `check.py` compares outlines and boxes with the old gun, `motion.py` moves bolt, handle and magazine, `shot.py` takes pictures, `export.py` writes the FBX. `card.py` draws the wrap test card. `old.py` draws an old gun from its measurements.
- `ar.py` holds the parts of the other AR rifles that the M4 lacks; `guns.py` puts those guns together from `m4.blend` and `ar.blend`, one new mesh for every gun that shared the old one. `sightline.py` looks along the irons as the game does.

## How Roblox lays pictures on a gun (tested in Studio, 2026-12-30)

| Way | Follows the mesh's UVs | Can slide |
|---|---|---|
| MaterialVariant (every wrap now) | no: stamped on each part from that part's own middle, 2.19 studs a tile, so a big picture breaks at every part | no |
| SurfaceAppearance | yes | no setting for it |
| Texture | no: projected straight on each of the six faces | yes, OffsetStudsU / OffsetStudsV from a script |
| Decal | no: stretched over the face | yes, UVOffset from a script |

So illustrated wraps need a SurfaceAppearance on the parts of new guns (SkinLook would put a stored one on instead of the material); patterns, camo and colours can stay as they are. Sliding skins: six Textures a part, their offsets set from the part's place so the pattern runs on (previews/moving_skin_test.jpg). That works on the old guns too. Not looked at: what many of them cost on a phone, or how they look on bevels up close.

## Klobb M4-A1 TACTICAL (second draft, in ServerStorage.ZZGUN_ready, not used by the game)

The first draft was wrong in places (muzzle, rear sight, trigger guard, rails); this one takes its outlines from photos of the old gun (`kit.view`).

| Check | Result |
|---|---|
| Triangles | 5,930 with its iron sights, limit 6,000 |
| Box and place of each part | set equal to the old part's; the barrel is a little wider, being round instead of six-sided |
| Outline | 92-94% of the area shared with the old one's measurements, which fill in hollows |
| Bolt, charging handle, magazine | separate meshes, moved in Blender by GunBuilder's distances; the magazine is clear after .48 studs. Not tried in the game |
| UVs | nothing stretched by over 15%. A wrap's face (58% across, 42% down its picture, as in the ten anime wraps) lands on the receiver on both sides (`kit.FACE`, `kit.SPOT`); on the stock its next copy is cut by the stock's shape. seen in Studio too |
| In Studio (2026-12-30) | uploaded as model 79012418308831 (group, approved); 5,930 triangles by Roblox's count; every part where the old one is |
| GunBuilder in Edit | with irons, the standard sight and each of the 9 attachments: same sight line, hand points, bolt and handle travel as the old gun (0.0000) |
| Wraps in Studio | Ion Circuit, Pearl Iris and Retro Rose as SurfaceAppearances (previews/m4_studio_wraps.jpg): the face is whole on the receiver on both sides; magazine release, bolt catch and port still cross it, the stock cuts its copy |
| Faults found there, mended in Blender but not in the uploaded copy | a thin gap between trigger guard and grip, a slightly squeezed receiver, handguard holes that did not go through, and the rear sight's hole .021 stud too low, so its plate stood in the aiming line. Now 5,904 triangles (`out/m4.blend`, `out/m4.fbx`); the previews show the uploaded one |
| Not tested | hands and reload in play, the change to SkinLook, optics by eye |

A new mesh has a new id, so these have to change with it: `WeaponModels` (skins know parts by mesh id), and `GunModels` and `ReloadHolds` for the guns where they name a mesh by number.

The importer turned this upload's meshes half way round, so `ZZGUN_ready` has each part turned back by 180 degrees; `export.py` now turns them beforehand (not yet tried with an upload).

## C8-Tactical and Klobb POLICE M4-A1 (Blender only, nothing of them in Studio yet)

Both are the M4's new parts at their old places, plus a carry handle (500 triangles, both guns), a round handguard (1,554, Police; the XR177 will use it too) and a polymer magazine (390, C8). `out/ar.blend`, `out/ar.fbx`.

| Check | C8-Tactical | Police M4-A1 |
|---|---|---|
| Triangles with irons, limit 6,000 | 5,996 | 5,988 |
| Box and place of each part | the old ones, barrel .017 wider | the same |
| Outline shared, side / top / end | 94.0 / 92.4 / 92.4% | 95.4 / 93.9 / 93.7% |
| Bolt, charging handle, magazine | separate; magazine clear after .60 studs | separate; magazine clear after .48 studs |
| Carry handle | its own mesh, comes off | its own mesh, comes off |
| Aiming line through the irons | free up to the front post | free up to the front post |
| UVs of the new parts | nothing stretched by over 15% | the same |
| Test wrap in Blender | face whole on the receiver, both sides; controls and port cross it, the stock cuts its copy | the same |
| Not tested | in Studio at all: GunBuilder, attachments, hands, reloads, wraps | the same |

The handguard has six shallow grooves round it that the old one lacks (the real one is ribbed); the outline is unchanged.

## Klobb XR177 and Klobb M-16-A1 (Blender only, nothing of them in Studio yet)

Both have the M4's receiver with a carry handle that is part of it (`m4.receiver(r, fixed=True)` and `ar.handle`), and share a trigger, the receiver's pins and a 20-round magazine. The M-16-A1's barrel and front sight are part of its receiver's mesh, and handguard, stock and grip are one mesh, as in the old gun.

| Check | XR177 | M-16-A1 |
|---|---|---|
| Triangles with irons, limit 6,000 | 5,512 | 4,652 |
| Box and place of each part | the old ones, barrel .017 wider | the old ones |
| Outline shared, side / top / end | 93.9 / 94.3 / 95.2% | 92.7 / 94.9 / 94.4% |
| Bolt, charging handle, magazine | separate; magazine clear after .24 studs | the same |
| Aiming line through the irons | free up to the front post | free up to the front post |
| UVs of the new parts | nothing stretched by over 15% | the same |
| Test wrap in Blender | face whole on the receiver, both sides | the same, and a second whole face on the stock |
| Not tested | in Studio at all: GunBuilder, attachments, hands, reloads, wraps | the same |

Studio's picture area was in use by another session, so these two were drawn from measurements alone, which fill in hollows. Compared by eye in Studio since, on the left side: the carry handles' windows were too short and square and have been redrawn (below). The right side with the ejection port is still to be compared.

## The five rifles in Studio (uploaded 2026-12-30 with the user's OK)

First uploads (faults, no longer used): models 83566500726901 (m4) and 100002275089147 (ar). See "Second upload" at the end for the ones in use.

| Check in Studio (Edit mode) | Result |
|---|---|
| Direction (the half turn in `export.py`) | right way round, no turning needed |
| Sizes before fitting | as the old parts; only the round barrel is .017 wider |
| Triangles counted by Roblox | M4 5,904, C8 5,996, Police 5,988, XR177 5,512, M-16-A1 4,652 |
| Different meshes for the five guns | 22 |
| The game's GunBuilder, old against new, irons, default and each attachment | 11 of 11 fittings each: same number of parts, sliding parts and magazine, same attachment points (difference 0.0000) |
| Not tested | hands and reloads in play |
| Pictures, left side: old and new, one wrap (Ion Circuit), usual sight, bolt back and magazine out | `previews/five_rifles_studio.jpg`, `previews/five_rifles_wrap_sight_moved.jpg` |

**Mended after those pictures, in Blender and `out/` only (the uploaded copies still have the faults; a new upload needs the user's OK):** both carry handles have the old guns' long round-ended window; the older receiver has the lug round its front pin; the magazine well's lip has no bevel any more, since it was thinner than a pixel and is the likely cause of a dashed line there. Now: M4 5,856, C8 5,948, Police 5,940, XR177 5,538, M-16-A1 4,678 triangles; aiming lines free up to the front post, magazines slide out clear. Not looked at yet in Studio: the right side, close-ups, other wraps.

## Klobb M1911, Hawk & Little PX9109L and AceShot .45 (Blender only, nothing of them in Studio yet)

`colt.py` builds eleven parts for the three (`out/colt.blend`, `out/colt.fbx`); the PX9109L differs from the M1911 by its trigger, the AceShot by slide, barrel with levers, and trigger. Drawn from measurements (`measure.luau`, a ray every .006 studs), no photos.

| Check | M1911 | PX9109L | AceShot .45 |
|---|---|---|---|
| Triangles, limit 6,000 | 4,489 | 4,597 | 4,581 |
| Box and place of each part | the old ones | the old ones | the old ones |
| Outline shared, side / top / end | 96.1 / 94.0 / 95.3% | 96.0 / 94.0 / 95.3% | 96.8 / 93.4 / 94.9% |
| Slide | its own mesh, goes back .179 studs over the barrel | the same | .256 studs |
| Magazine | its own mesh, touches nothing after .18 studs | the same | the same |
| Aiming line through the irons | free up to the front sight | the same | the same |
| UVs | nothing stretched by over 15% | the same | the same |
| Test wrap in Blender | whole face on the grip, both sides; no face fits on the slide | not pictured (same parts) | as the M1911, a lever crosses the hair |
| Not tested | in Studio at all: GunBuilder, attachments, hands, reloads, wraps | the same | the same |

A pistol's wrap picture covers .95 studs (rifles 2.19), so that a face fits the grip. The slide is solid but for the port and the muzzle, so the overlap check always names the parts inside it. Left out on purpose: two odd shards on the old gun's left grip and by its safety; the grip screws and the plunger tube are there instead.

## Forge Tac SCAR L and SCAR H (Blender only, nothing of them in Studio yet)

`scar.py` builds fifteen parts for the two (`out/scar.blend`, `out/scar.fbx`). Drawn once, in the L's place, off Studio photos and measurements; the H's body, bolt and rails are the same drawings pulled to where the old H had them (HX, HC, HY). The H's Stock End is the L's mesh at the H's size, as in the old guns. The L's magazine is the M4's.

| Check | SCAR L | SCAR H |
|---|---|---|
| Triangles, limit 6,000 | 5,584 | 5,546 |
| Box and place of each part | the old ones, but the round barrel is .017 wider | the same |
| Outline shared, side / top / end | 94.3 / 91.6 / 92.8% | 94.0 / 89.9 / 90.1% |
| Bolt with its handle | its own mesh, goes back .458 studs along its slot | .443 studs |
| Magazine | its own mesh, touches nothing after .70 studs | after .28 studs |
| Aiming line through the irons | clear | clear |
| UVs | nothing stretched by over 15% | the same |
| Test wrap in Blender | whole face over the magazine well on both sides; the bolt catch crosses one eye on the left, the release button one on the right | not pictured |
| Not tested | in Studio at all: GunBuilder, attachments, hands, reloads, wraps | the same |

With the bolt back, the two front vents show the body's own colour instead of black. The H's magazine is as wide as its receiver, so its receiver is widened round the magazine, and the magazine's lips are narrower than the old ones so that they stay behind the bolt.

## The rifles in Studio, second round of pictures (2026-12-30)

`previews/rifles_right_studio.jpg` (old left, new right, from the right side) and `previews/five_rifles_five_wraps.jpg` (Green Camo, Jade Scales, Crimson Circuit, Molten Lava, White Arctic; both sides). The wraps were put on by hand as MaterialVariants, not by SkinLook. Faults found and mended in Blender and `out/`, in the second upload since: the selector pin over the grip was buried on the M4, C8 and Police M4 (the receiver was fitted .0045 off to the side), and the back of the XR177's and M-16-A1's carry handle had a bump. Triangles now: XR177 5,506, M-16-A1 4,646, others as before.

## Second upload, all ten guns in Studio (2026-12-30)

Uploaded to the group, all approved: `out/m4.fbx` = 91761691629064, `out/ar.fbx` = 113282841880475, `out/colt.fbx` = 132846662044871 (the mended pistols; the first try, 97799488324024, has the faults below and is not used), `out/scar.fbx` = 104502515405600. `assemble.luau` puts the ten guns together in `ServerStorage.ZZGUN_ready`, in the old guns' own grouping (the SCAR L's rear sight is a small model). The game does not use them; the old guns are untouched.

| Check in Studio | Result |
|---|---|
| GunBuilder, old against new: irons, default sight and each of the 9 attachments | 11 of 11 on each of the ten guns: same parts, same attachment points, same slide and bolt travel (difference 0.0000) |
| Slide, bolt, magazine | separate; moved by hand and pictured. Not tried in a match |
| Wraps | one of five real wraps on each gun, both sides, put on by hand as MaterialVariants, not by SkinLook |
| Mended rifle faults | selector pin shows, carry handle back is straight |
| Not tested | hands, reloads, shooting in a match; illustrated wraps through SkinLook |

Pictures: `previews/pistols_scars_old_new_studio.jpg` (old left, new right), `previews/pistols_scars_wraps_studio.jpg`.

**Pistols mended and uploaded again the same day.** In Studio: size and place of every part the old ones, GunBuilder 11 of 11 on each of the three. Pictured in Studio since: `previews/pistols_mended_studio.jpg` (old left, new right) and `previews/pistols_mended_wraps_studio.jpg` (Green Camo, Molten Lava, Jade Scales, put on by hand). Close pictures next to the old guns showed what the ray measurement had hidden: the AceShot had a long lever over the grip that the old gun does not have (it has the M1911's round button), the step along the front of the slide was missing, six grip lines instead of twelve, a wider rear sight on the AceShot, a made-up safety lever on the right (the old ones have three pin heads), front sight .03 too far forward, thicker trigger guard, a square port. Now `previews/pistols_old_new.jpg`. Triangles: M1911 4,877, PX9109L 4,985, AceShot 4,933; boxes exact; outline side/top/end 96.0/94.0/95.4, 95.9/94.0/95.4, 96.6/93.7/95.5%; magazine free after .18; the aiming line meets only the front sight's own tip on the M1911 and PX9109L, clear on the AceShot. The numbers in the pistol table above are from before. **Lesson: always lay a close photo of the old gun beside the new one, both sides.**

## Kalash-200, MP-5, E22 and AWPer (uploaded, in ServerStorage.ZZGUN_ready, not used by the game)

`kalash.py`, `mp5.py`, `e22.py`, `awper.py`, one file each (`out/<gun>.blend`, `out/<gun>.fbx`), drawn from the measurements and close photos of both sides (`data/photos`). `previews/four_old_new.jpg`, `previews/four_wrap_test.jpg`.

| Check | Kalash-200 | MP-5 | E22 | AWPer |
|---|---|---|---|---|
| Triangles, limit 6,000 | 5,899 | 5,494 | 5,146 | 5,928, of which its scope 1,542 |
| Box and place of each part | the old ones, barrel .0097 taller and wider | the old ones | the old ones | the old ones |
| Outline shared, side / top / end | 94.2 / 93.2 / 89.5% | 93.8 / 96.7 / 94.8% | 92.8 / 92.8 / 93.7% | 94.0 / 92.9 / 89.9% |
| Bolt | its own mesh | bolt and cocking handle, each its own | its own mesh with the handle on top | its own mesh with its handle; shroud apart |
| Magazine | its own mesh, touches nothing after .28 studs | after .42 | after .28 | after .14 |
| Aiming line through the irons | meets only the front post's tip | the same | clear | through its own scope only |
| Scope | none | none | none | two meshes of their own (body, glass), smooth base on the receiver's rail; comes off |
| UVs | nothing stretched by over 15% | the same | the same | the same |
| Test wrap in Blender | face on the magazine | face over the magazine well, the ejection port cuts one eyebrow on the right | small face on the hand guard (its picture covers 1.6 studs, not 2.19: nothing else is tall enough) | face over the magazine and again on the stock, bolts cross it |
| Uploaded model (group, approved) | 83005493089456 | 112850228968038 | 121960841837323 | 71752933114747 |
| Triangles counted in Studio | 5,899 | 5,494 | 5,146 | 5,928 |
| GunBuilder, old against new, irons + default + nine attachments | 11 of 11 the same | 11 of 11 | 11 of 11 | 11 of 11 (its scope makes way for another sight) |
| Wrap put on by hand in Studio | Crimson Circuit, clean | Jade Scales, clean | Green Camo, clean | Molten Lava, clean |
| Not tested | hands, reloads and shooting in play; illustrated wraps through SkinLook | the same | the same | the same |

In Studio: `previews/four_studio.jpg`, `four_studio_right.jpg` (old above, new below), `four_studio_wraps.jpg` (a wrap; bolt back and magazine out, moved by hand). The MP-5 is not in `WeaponModels` or `Skins`, so no wrap reaches it in the game today; the wrapped parts in the picture are my choice.

The bolts run inside the receiver and overlap it there, out of sight, as in the old guns. The AWPer without its scope has a toothed rail where the old one was smooth under the scope.

Photos of the next old guns are in `data/photos` (camera 2.6 studs away, AWPer 3.4, FOV 70, aimed at the gun's middle).

## All 43 guns and the RC Scope in Studio (2026-12-30, evening)

The user's words: "go ahead and finish all, turn on auto, do not ask anymore for the rest of the weapons". The last 30 models were uploaded one file each to the group (all approved) and put together in `ServerStorage.ZZGUN_ready` (44 models now). The game does not use them yet.

| Gun | Made by | Triangles (Roblox's count) | Parts | UV area stretched, worst part | Model |
|---|---|---|---|---|---|
| Charlie and Satina USP .45 | `usp.py` | 5,626 (its magazine is in it twice, as in the old gun) | 6 | 0.0% | 104280618827312 |
| Bloxxing Hi-Power | `hipower.py` | 5,834 | 9 | 0.0% | 72982889748835 |
| Hawk & Little P226 | `p226.py` | 5,800 | 5 | 0.0% | 97665146586423 |
| Bernadetta M92FS | `m92fs.py` | 5,743 | 7 | 0.0% | 106214257774285 |
| AM D151 | `d151.py` | 5,491 | 9 | 0.0% | 74569408050261 |
| Wolfram PP7 | `pp7.py` | 4,808 | 7 | 0.0% | 98739025853028 |
| Makarova | `makarova.py` | 4,639 | 5 | 0.0% | 122504537683874 |
| L35 | `l35.py` | 5,428 | 6 | 0.0% | 134981749667781 |
| XRK Blox-Kite | `kite.py` | 5,212 | 5 | 0.0% | 93185828249160 |
| Kastet (One Hand) | `kastet.py` | 5,176 | 3 | 0.2% | 135354676538830 |
| Singuard Arms PBX-45 | `pbx45.py` | 5,885 | 6 | 0.0% | 72157640646299 |
| Geist 17 | `geist.py` | 3,594 | 4 | 0.0% | 82353146001670 |
| CGS Takedown .30 | `cgs.py` | 5,777 | 6 | 0.0% | 117861180676479 |
| KPFD-408 | `kpfd.py` | 5,960 | 7 | 0.0% | 104393875192835 |
| FAL | `fal.py` | 5,794 | 6 | 0.0% | 100997257492254 |
| Bernadetta LK-160 | `lk160.py` | 5,920 | 7 | 0.0% | 90214336067756 |
| M-82 | `m82.py` | 5,969 | 8 | 0.3% | 121698761872022 |
| Forge Tac Inception | `inception.py` | 5,994 | 10 | 2.6% | 127875504165646 |
| RC BALLISTA | `ballista.py` | 5,876 | 8 | 0.1% | 71046016319444 |
| Charlie & Satina MP-7 | `mp7.py` | 5,815 | 12 | 0.0% | 80185013784542 |
| Bernadetta KPX | `kpx.py` | 5,915 | 7 | 0.0% | 76130371815632 |
| Charlie and Satina UMP-45 LW | `ump.py` | 5,374 | 5 | 0.0% | 109466377884211 |
| Tecci | `tecci.py` | 4,904 | 4 | 0.2% | 83941880663117 |
| Uzi | `uzi.py` | 4,478 | 5 | 0.0% | 83060232122703 |
| U-100 MK II | `u100.py` | 5,977 | 6 | 12.7% | 96431850363906 |
| M-60 | `m60.py` | 5,841 | 7 | 0.9% | 72935671072647 |
| 1887 | `w1887.py` | 3,366 | 4 | 0.0% | 75958215853483 |
| Bloxchester 1894 | `blox94.py` | 3,750 | 8 | 0.0% | 106883073930468 |
| M1014 | `m1014.py` | 4,908 | 4 | 0.0% | 130112278246468 |
| RC Scope | `rcscope.py` | 2,062 | 2 | 0.2% | 123877973285580 |

The U-100's 12.7% is its drum, on purpose: its sloping sides are mapped flat from the side so that a picture stays in one piece, which stretches it by up to 1.25 times there.

How: `run.py` builds, `export.py` writes `out/<key>.fbx`, upload, insert as `ServerStorage.ZZGUN_new_<key>`, run `assemble2.luau` once, then the line `assemble2.py <keys>` prints. It copies the old gun whole and swaps only the meshes, so joints (USP), nested parts (M92FS) and groups stay. The `.blend` files of these 30 are not in the repo: `run.py` makes them again in a second.

| Checked in Studio | Result |
|---|---|
| Size and place of every part against the old gun | the same (0.0000), but the barrels of the M4 family, SCAR H and Kalash-200: round now, .01-.02 stud wider, on purpose |
| Triangles by Roblox's count | all under 6,000: 3,366 (1887) to 5,994 (Inception) |
| `test.luau`: the game's own GunBuilder, old against new, irons + default sight + each of the 9 attachments | 473 of 473 the same on 43 guns: same parts, magazine, sliding parts, attachment points, slide way and travel. Inception and Ballista only with their new part numbers (below) |
| The game's own SkinLook, every wrap in every condition on the 15 skin guns | 2,655 of 2,655: the same parts get the same material and colour on old and new, with the new part numbers |

| Checked in Blender | Result |
|---|---|
| Slides, bolts, levers, magazines | separate meshes; magazines come out straight and clear on most. Slight touch on the way on L35, PP7, P226, Hi-Power, D151, CGS and Ballista (they slide through a wall of the grip or well by a few hundredths) |
| Aiming over the irons | clear or only the front sight on the guns with irons; Ballista has none of its own |

**Not tested:** hands, reload moves and shooting in a match; the 30 new ones have not been looked at in Studio itself (the Mac was locked, so Studio drew no picture); picture wraps through SkinLook (wraps are MaterialVariants now, which do not follow a model's UVs).

**Scripts that know parts by mesh number** and have to get the new numbers when the guns are switched (`data/new_ids.txt`: gun, part, old, new): `GunModels` (4 numbers: Ballista and Inception, Rack and Mag), `ReloadHolds` (LidMesh and BeltMesh of the M-60), `WeaponModels` (111 lines, also in the lobby place). Until then the old guns stay as they are. The RC Scope is in the game twice (`Guns.Attachments` and `Models.Attachments`): swap both.

## Switched over (2026-12-30, "Switch them")

The game and the lobby place use the new guns now. The old ones (43 guns, the RC Scope twice) are whole in `ServerStorage.OldGuns` in both places. To go back: put them back in `Assets.Models.Guns` / `Models.Attachments` and undo the numbers below.

| Place | Changed |
|---|---|
| Game | 43 guns and both RC Scopes; `WeaponModels` 111 numbers, `GunModels` 4, `ReloadHolds` 2 (scripts mirrored in `src`, same text but for `GunModels`, whose live copy already had newer lines than the repo) |
| Lobby | the same models by `ApplyMesh` with the numbers of `data/new_ids.txt`; `WeaponModels` 111 numbers, `GunModels` 2 (its older copy has no Mag numbers); it has no `ReloadHolds` |

One old mesh can stand for two new ones: 4357277365 (trigger of the Hi-Power and of the AceShot) and 4921293396 (MP-7, front and rear sight).

| Checked after the switch, live scripts, no playtest | Result |
|---|---|
| Game: GunBuilder, new against `OldGuns` | 473 of 473 the same |
| Game: SkinLook, every wrap and condition | 2,655 of 2,655 the same |
| Game: first-person view with real arms, a whole reload and a slide pull | 43 of 43 without an error; magazine leaves and comes back to its place, slides move (Kastet has none; 1887, Bloxchester and M1014 load shells) |
| Game: looked at, both sides | the 30 newer models, `previews/studio_newer_30.jpg` |
| Game: hands, sights and reload poses looked at | M-60, P226, Ballista, LK-160, 1887, Inception, Uzi, Hi-Power; 1887, Hi-Power, Inception and LK-160 beside the old gun: hands the same |
| Lobby: GunBuilder, a wrap on each skin gun, the menu's weapons | 43 of 43, 15 of 15, all 21 made with no part missing |

Not tested: a real match (shooting, other players' view, the published game). The gun drawings in `StarterGui` still show old guns; the game never shows them.
