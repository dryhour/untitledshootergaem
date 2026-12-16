# untitledshootergaem
w/ shak


## Working with Rojo

1. `aftman install` (gets Rojo and Wally), then `wally install` (gets the packages).
2. Open the game's place in Roblox Studio.
3. `rojo serve`, then press Connect in the Studio Rojo plugin.

Only the scripts under `src/` are synced. These live in the Studio place, not in this repo:

- `ReplicatedStorage.Shooter.Inputs.GunContext`: `Fire`, `Aim`, `Reload`
- The gun tools (tagged `Gun`) and target dummies (tagged `Dummy`)

So a place made with `rojo build` has the code but is not playable on its own.

## Layout

- `ServerScriptService/Services`: server services, started by `Server.server.luau`.
- `StarterPlayerScripts/Controllers`: client controllers, started by `Client.client.luau`.
- Client and server talk through [Networker](https://github.com/leifstout/networker).
- Movement: Shift walks, Ctrl or C crouches. Tune it in `ReplicatedStorage/Shared/MovementConfig`.
