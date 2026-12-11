# RUSH

An original Roblox battle royale. Up to ~100 players queue from the lobby,
drop into a match, loot, survive the shrinking zone, and the last one standing wins.
Winners earn coins that are spent on cosmetics only (no pay-to-win).

> **New here? Start with [docs/SETUP.md](docs/SETUP.md).** It walks you through getting
> this code into Roblox Studio step by step, with no copy-pasting of scripts.

## How this repo works

All game **code** lives in this GitHub repo as plain text files. A free tool called
**Rojo** watches those files and pushes them into Roblox Studio live. So the loop is:

1. Code changes land on GitHub (for example from a pull request).
2. You click **Pull** in GitHub Desktop.
3. Rojo sees the new files and updates Studio by itself.
4. You press **Play** in Studio to test.

Things you build by hand in Studio (the map, parts, lighting, UI you draw) stay in the
place file and are saved to Roblox with **File > Publish to Roblox**, like normal.

## Two places, one experience

RUSH is one Roblox experience with two places:

| Place | What it is | Rojo project file | Code folder |
|-------|------------|-------------------|-------------|
| **Hub** (start place) | The menu lobby: your character, the Locker, and the queue | `default.project.json` | `src/hub/` |
| **Match** | The battle royale map where the match is played | `match.project.json` | `src/match/` |

Code used by both places goes in `src/shared/`. Players are moved between the places
with `TeleportService`, and progress (coins, cosmetics) is saved with DataStores.

## Folder layout

```
rokit.toml               tool versions (Rojo), installed with `rokit install`
default.project.json     Hub place  -> run `rojo serve`
match.project.json       Match place -> run `rojo serve match.project.json`
src/
  shared/                ReplicatedStorage.Shared  (both places)
    Config.luau          game name, version, place IDs
    MatchConfig.luau     match timings, storm stages, test settings
    Items.luau           weapons, heals, ammo, rarities, loot chances
    MapLayout.luau       island size and named places
    StormMath.luau       storm circle math (server and clients agree)
    Remotes.luau         messages between server and players
    TeleportHelper.luau  teleports between hub and match, with retries
    Cosmetics.luau       Locker outfits and Breaker skins (looks only)
  hub/
    server/              ServerScriptService.Hub (lobby stages, Locker, matchmaking queue)
    client/              StarterPlayer.StarterPlayerScripts.Hub (lobby menu, camera, queue panel)
  match/
    server/              ServerScriptService.Match (map, loot, weapons, storm, match flow)
    client/              StarterPlayer.StarterPlayerScripts.Match (HUD, controls, storm wall)
    character/           StarterCharacterScripts (turns off auto-healing)
docs/
  SETUP.md               beginner setup guide
  MATCH_PROTOTYPE.md     how to test the match
  PUBLISHING.md          publish both places and test the queue
```

File name endings tell Rojo what to make in Studio:

- `Something.server.luau` becomes a **Script** (runs on the server)
- `Something.client.luau` becomes a **LocalScript** (runs on each player's device)
- `Something.luau` becomes a **ModuleScript** (shared code other scripts `require`)

## Status

**Phase 1: playable match prototype.** The Match place has a grey-box island, 3 weapons,
floor loot, the 7-stage dynamic storm, eliminations and a winner screen.
**To try it, follow [docs/MATCH_PROTOTYPE.md](docs/MATCH_PROTOTYPE.md).**
**Phase 2: lobby, queue and teleport.** The Hub place is a menu lobby (your character on a
stage, HOME and LOCKER tabs) with a shared Solo queue that sends players into a private
match and back.
**To publish and test it, follow [docs/PUBLISHING.md](docs/PUBLISHING.md).**

## Cost

Everything used here is free: GitHub, GitHub Desktop, Rokit, Rojo and Roblox Studio.
