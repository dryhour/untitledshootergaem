# Lobby redesign: approved 2026-12-28, being built in the lobby place
**Built so far (2026-12-28):** the top bar, the social rail, Home, Play with its queue, match found, the Locker with each gun's skins, and Cases with what is inside and what comes out, the Market (browse, sell, your listing), Career, the friends panel with invites and other players' careers, the points window, Agents (all of them, one agent, their abilities and guns, buying) and Settings, and a controller on every page and pop-up (`Lobby/PadMenu`, `Components/Menu/Layers`): A selects, B goes back, LB/RB change the page, X the tab, Y the friends, the right stick scrolls. **Still to do:** a try with a real controller in the published lobby.
Scripts: `Interface/Components/Menu/*` (Kit, Tile, NavBar, PartyCard, Rail, MostPlayed, Found, Pictures) and `Interface/Lobby/` Stage (the screen and window), Pages (switching), Home, Play, Queue, Careers. The old page builder, MainMenuDesign, is still in the place, unused. Locker and Cases: `Lobby/Crates` runs both, with `Components/Crates/` SkinList (the guns), SkinPage (one gun), CrateCard, OddsPanel (inside), Opening, InspectPanel, ItemTile, Turning and Weapons; what opens over everything (filter lists, inspect, opening) is in a gui of its own, CratesOver. RewardTile and Style are the old look. Career: `Lobby/Career` (the page) and `Components/Social/CareerView` (what is in it, also used by CareerPanel, someone else's career), with `Components/Menu/` AgentsPlayed (most played) and Tabs (the buttons in a window's top). SkinFilters takes other lists, so the market uses it too. `up/rays.py` draws the light behind a reward. `up/tiles.py` makes the menu's uploaded pictures; their ids are in Pictures. Agents: `Lobby/Roster`, with `Components/Menu/` AgentCard, AgentPanel, Standing (the agent on the right with their name behind them), GunPicture and AgentWords (the lines about each one: change them there); the pictures behind them are `up/scene_*.jpg` (`up/scenes.py`). Shak's older page, `Lobby/Operators`, is still in the place, not shown. Settings: `Lobby/Settings` with SettingRow and KeyList; the crosshair editor is the match's own (`Interface/Game/CrosshairEditor`). A setting added to the match's panel has to be added to SECTIONS there too.

The pictures: `screens/` has them; `sh shoot.sh [names]` draws them again from `screens.js`, `data.js`, `ui.css`; `art.py` makes `img/` from Studio captures and `cuts.sh`'s agents. All player names, levels and stats in them are made up.

## Look: the first round's pictures, a little in the game's style (third round, 2026-12-28)
A plain, flat version was tried and turned down ("Why does it look like that"): follow `screens/` from the first round (commit 4f58ae5), keep the top bar with the diamond, and don't let it get bulky. Pictures of it in Studio: `built/`.
- Text Roboto, Heavy for the big names; second lines grey. White button, black text. Everything square, with thin lines.
- Top bar: thin and dark, the open page lit with a white line under it; the diamond in the middle is PLAY, and turns white with the time while searching.
- A page: a small HOME / PAGE line, its name in capitals, tabs as small boxes under it (beside it on a phone).
- Cards: a picture, corner marks, dark rising from the bottom with the name on it. Picked = white line.
- Skins: a steel card with light behind the gun, the rarity's colour rising from the bottom and a line of it.
- Agents: the picked one stands on the right with their name faint behind them; the world is darker behind them.
- Boxes with words or numbers: dark, see-through, one thin line. Green, red and the rarities' colours only where they mean something.
- 3D agents standing in the lobby were tried and turned down.

## Screens
Top bar everywhere (HOME, AGENTS, LOCKER, PLAY in the middle, CASES, MARKET, CAREER, level, SP and +, SETTINGS), party and friends down the right edge (17 opens from it).
1 home, 2 play, 3 queue, 4 found, 5 agents, 6 agent, 7 ability, 8 locker, 9 skins of one gun, 10 cases, 11 inside a case, 12 what came out, 13 market, 14 sell, 15 career, 16 points, 17 friends, 18 settings.

## Build order, each its own change, tried in the lobby place before the next
1. The frame: top bar, screen switching, back button, party rail. The old pages open inside it, so the lobby works all the way.
2. Home and Play (queue, match found).
3. Locker and one gun's skins; Cases, inside, what came out.
4. Market, Career, Friends, Points: same services, new layout.
5. Agents (Shared/Agents already has kits, prices, colours) and most played.
6. Settings; phone and controller pass on every screen.

## New work, not only layout
- Most played and per-agent stats: count MatchHistory (it stores agent, kills, deaths); check how many matches it keeps.
- The ability page has the icon where the mock-up has a clip: there are no clips yet.
- Party cards show 5; Config.MaxPlayers lets a party hold 10.
- 11 newer guns take no skins, so they are not in the locker.
- Cases are called CASE 1-3 and CRATE 4-5.
