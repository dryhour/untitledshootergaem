# untitledshootergaem
w/ shak


## Working with Rojo

1. `aftman install` (gets the Rojo version listed in `aftman.toml`).
2. Open the game's place in Roblox Studio.
3. `rojo serve`, then press Connect in the Studio Rojo plugin.

Only the scripts under `src/` are synced. These live in the Studio place, not in this repo:

- `ReplicatedStorage.Shooter.Remotes`: `Fire`, `Reload`, `HitConfirm`, `ShotFx`
- `ReplicatedStorage.Shooter.Inputs.GunContext`: `Fire`, `Aim`, `Reload`
- The gun tools (tagged `Gun`) and target dummies (tagged `Dummy`)

So a place made with `rojo build` has the code but is not playable on its own.
