# Lobby redesign: mock-ups, waiting for the owner's changes and approval
Nothing of this is in the game. `screens/` has the pictures; `sh shoot.sh [names]` draws them again from `screens.js`, `data.js`, `ui.css`; `art.py` makes `img/` from Studio captures and `cuts.sh`'s agents. All player names, levels and stats in them are made up.

## Screens
Top bar everywhere (PLAY, HOME, AGENTS, LOCKER, CASES, MARKET, CAREER, level, SP and +, SETTINGS), party and friends down the right edge (17 opens from it).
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
- Agents pages and the ability clip. Pictures need uploading to the group, a few at a time.
- Settings in the lobby: the modules are only in the game place's screen now.
- Party cards show 5; Config.MaxPlayers lets a party hold 10.
- 11 newer guns take no skins, so they are not in the locker.
- Cases are called CASE 1-3 and CRATE 4-5.
