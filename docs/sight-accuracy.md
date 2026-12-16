# How the aim-down-sights accuracy was fixed

## The problem

Aiming down sights didn't line the sights up with where the bullets go. On some guns,
such as the Klobb, the sights looked right but the shots landed high.

## How aiming works

- **Bullets** always leave from the camera, straight through the middle of the screen
  (plus spread). The gun model doesn't affect where they go.
- **The gun** is placed by `GunController` each frame:
  `offset = cfg.HipOffset:Lerp(cfg.AimOffset, aim)`. The viewmodel is pivoted to
  `camera.CFrame * offset`.
- **The pivot point** is the gun's `Sight` attachment. `ViewmodelController` sets
  `body.PivotOffset = Sight.CFrame`. So when fully aimed, the `Sight` point sits
  `AimOffset` away from the camera.

So aiming is only accurate if two things hold:

1. `Sight` lies on the gun's real sight line: the rear notch, the front post, or a holo's
   window.
2. `AimOffset` has no sideways or up/down part, so that sight line goes through the
   middle of the screen.

## What was wrong

1. **The `Sight` point was a guess.** `GunBuilder` put it at the **top of the model's
   bounding box**, a little behind the grip. That is only the real sight line when the
   tallest thing on the gun is the sights. On the Klobb, the top of the box is the small
   rear-sight block and the front sight, but the opening you look through sits lower.
   That put the opening about 30 px below the centre of the screen, so shots went high.
   On the 1887, the back of the receiver blocked the view of the barrel and its bead.
2. **`AimOffset` was 0.01 studs low** (`CFrame.new(0, -0.01, -0.75)`, and
   `CFrame.new(0, -0.01, -1.3)` for pistols). Even a gun with a perfect `Sight` aimed
   slightly off. The USP was about 3 px low.

## How it was measured

The gun meshes can't be read from code (`EditableMesh` has no permission for these assets).
So each gun was measured by eye, in a playtest:

- A copy of each gun was placed in front of a debug camera that looks straight at its side.
  It was shown with a green scale (ticks every 0.25 studs) and a red line at the old
  `Sight` height.
- From those pictures I read the heights of the rear sight, front sight and top of the
  receiver, in the gun's own space (`-Z` = muzzle, `+Y` = up, 0 = middle of the box).
- For small details (the 1887's bead), a zoomed side camera with 0.01-stud ticks was used.
- Holo positions were then tried on the real guns in a playtest. A cyan cross marked the
  exact middle of the screen, and each holo's height was adjusted until the red dot sat
  on it.

## The fix

### 1. `AimOffset` is now centred (`GunConfig.luau`)

```lua
AimOffset = CFrame.new(0, 0, -0.75), -- the sight line goes through the middle of the screen, where bullets go
-- Pistols:
AimOffset = CFrame.new(0, 0, -1.3),
```

This alone fixes guns whose sights are level with the top of the model:

- **USP .45:** the front and rear sights both top out at y = 0.347, the box top.
- **1887:** the bead's top is at y = 0.445, the box top. The receiver top is about
  0.43–0.44, so the bead just shows above it.

### 2. Holo sights on the guns whose top isn't the sight line (`GunBuilder.luau`, `GunModels.luau`)

The Klobb, FAL, MP-5, U-100, Bloxchester and M1014 now get a holo sight. Its window
defines the sight line, so the aim point no longer depends on the model's shape.

New fields in `GunModels.Guns`:

| Field | Meaning |
|---|---|
| `Holo = { along, height }` | Where the holo's underside sits, in the file's usual fractions (0 = muzzle … 1 = stock, 0 = bottom … 1 = top). |
| `HoloRiser` | Extra studs of height, to clear things on top of the gun. |
| `Remove = { names }` | Model parts that are deleted because they'd block the holo. |

What `GunBuilder.build` does with them:

1. It **measures the model first, then deletes the `Remove` parts.** That way the
   bounding box, and so every Grip/Fore/Muzzle fraction, stays the same.
2. `buildHolo` **builds the sight from welded parts**: a clamp, a body, two side walls, a
   roof, a tinted glass, and a neon reticle (a dot plus a ring of 24 segments).
3. It returns the height of the middle of the window, and **the `Sight` attachment is
   moved to that height.** Its front-to-back position stays where it was, so the eye
   distance doesn't change. With `AimOffset` centred, the middle of the window, and the
   red dot, land exactly on the middle of the screen.

**The reticle is sized by angle, not studs.** The builder knows where the eye will be
(`Sight.Z - AimOffset.Z`). So it sizes the dot (0.16°) and the ring (1.25°) to look the
same on every gun, however far the holo sits from the eye:

```lua
local function span(degrees) return (eyeZ - reticleZ) * math.tan(math.rad(degrees)) end
```

### Values per gun

| Gun | `Holo` | Riser | Removed | Sight line (y) |
|---|---|---|---|---|
| Klobb M4-A1 TACTICAL | 0.653, 0.834 | 0.06 | `Carry Handle` (the small rear-sight block) | 0.635 |
| FAL | 0.669, 0.89 | – | – | 0.495 |
| Charlie and Satina MP-5 | 0.589, 0.908 | – | – | 0.635 |
| U-100 MK II | 0.658, 0.76 | 0.21 (to clear its carry handle, which is part of the main mesh) | – | 0.723 |
| Bloxchester 1894 | 0.594, 0.894 | – | – | 0.646 |
| M1014 | 0.551, 0.929 | – | – | 0.538 |

The Klobb's riser keeps the dot above its front sight, which sits just under the
window's middle.

## Adding a holo to another gun

1. Find the spot on top of the receiver, in the gun's space (z along the gun, y up). Use
   studs at the gun's final scale.
2. Turn it into fractions: `along = z / length + 0.5` and `height = y / height + 0.5`.
   Length and height are the model's bounding box after `ModelScale`.
3. Add `Holo = { along, height }` to its entry in `GunModels.Guns`. Add `HoloRiser` if
   something on the gun sticks up into the window. Add `Remove` for parts that block it.

## Caveats

- **The final code hasn't been playtested.** The holo heights were tried in a live
  playtest with a prototype of the same code, and the final build produces exactly
  those sight heights. The finished build hasn't been run in a playtest since.
- **The hip-fire pose is measured from the `Sight` point.** So the holo guns now sit a
  little lower when not aiming, by the height their sight point rose (under 0.1 studs).
- **Other guns still use the bounding-box top.** Guns not in the loadout, without a
  `Holo` entry, keep the old guess. Any of them whose tallest part isn't the sights
  would need a holo, or a sight-height field of their own, to aim true.
- **The AWPer uses its scope overlay.** The 0.01 change to `AimOffset` doesn't matter
  for it.
