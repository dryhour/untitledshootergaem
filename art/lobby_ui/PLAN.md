# Lobby redesign: approved 2026-12-28, being built in the lobby place
**Built so far (2026-12-28):** the top bar, the social rail, Home, Play with its queue, match found, the Locker with each gun's skins, and Cases with what is inside and what comes out, the Market (browse, sell, your listing), Career, the friends panel with invites and other players' careers, the points window, Agents (all of them, one agent, their abilities and guns, buying) and Settings, and a controller on every page and pop-up (`Lobby/PadMenu`, `Components/Menu/Layers`): A selects, B goes back, LB/RB change the page, X the tab, Y the friends, the right stick scrolls. **Still to do:** a try with a real controller in the published lobby.
Scripts: `Interface/Components/Menu/*` (Kit, Tile, NavBar, PartyCard, Rail, MostPlayed, Found, Pictures) and `Interface/Lobby/` Stage (the screen and window), Pages (switching), Home, Play, Queue, Careers. The old page builder, MainMenuDesign, is still in the place, unused. Locker and Cases: `Lobby/Crates` runs both, with `Components/Crates/` SkinList (the guns), SkinPage (one gun), CrateCard, OddsPanel (inside), Opening, InspectPanel, ItemTile, Turning and Weapons; what opens over everything (filter lists, inspect, opening) is in a gui of its own, CratesOver. RewardTile and Style are the old look. Career: `Lobby/Career` (the page) and `Components/Social/CareerView` (what is in it, also used by CareerPanel, someone else's career), with `Components/Menu/` AgentsPlayed (most played) and Tabs (the buttons in a window's top). SkinFilters takes other lists, so the market uses it too. `up/rays.py` draws the light behind a reward. `up/tiles.py` makes the menu's uploaded pictures; their ids are in Pictures. Agents: `Lobby/Roster`, with `Components/Menu/` AgentCard, AgentPanel, KitRow, GunPicture and AgentWords (the lines about each one: change them there); the pictures behind them are `up/scene_*.jpg` (`up/scenes.py`). Shak's older page, `Lobby/Operators`, is still in the place, not shown. Settings: `Lobby/Settings` with SettingRow and KeyList; the crosshair editor is the match's own (`Interface/Game/CrosshairEditor`). A setting added to the match's panel has to be added to SECTIONS there too.

The pictures: `screens/` has them; `sh shoot.sh [names]` draws them again from `screens.js`, `data.js`, `ui.css`; `art.py` makes `img/` from Studio captures and `cuts.sh`'s agents. All player names, levels and stats in them are made up.

## Look: the game's own UI (second round, 2026-12-28)
Measured from UI_ShopScreen, UI_AgentSelect, UI_HUD and UI_SettingsGui in the match place; the game already draws all of it from Interface/Components (Parts, Shop, Hud), so build with those parts, not new ones.
- Text Roboto Bold; second lines 125,129,137 grey. White button, black text (LOCK IN).
- Window: header bar (black .7, title left, note right in .6 white, round top right corner) over a panel (black .4, dots, round bottom left corner); a white stroke that fades out from the round corner. = Armory.
- Cards: black .5, stroke 214,217,222; checkered footer with the name left and the price right. Picked = white stroke. = armor and gadget cards.
- Top bar: the round bar's double frame and corner marks; the diamond in the middle is PLAY, and shows the queue time.
- Agents: portrait cards, name, role, colour line and kit rows with prices. = agent select.
- Other buttons: white bars left and right. = prompts. Notices: the strip that fades to both sides. Settings: square knobs and value boxes.
- 3D agents standing in the lobby were tried and turned down: the agents stay as in the first round.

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
