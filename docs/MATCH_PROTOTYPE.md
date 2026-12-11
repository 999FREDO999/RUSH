# Match prototype (Phase 1): how to test it

This is the first playable version of a RUSH match: the island (see [MAP.md](MAP.md)), 3 weapons,
floor loot, the 7-stage dynamic storm, eliminations and a winner screen. Everything is
built by code, so you don't have to place anything in Studio, and no Creator Store
assets are used at all.

You need the setup from [SETUP.md](SETUP.md) done first (GitHub Desktop, Rojo, the Rojo plugin).

---

## 1. Get the code

1. Open **GitHub Desktop**, click **Fetch origin**.
2. Click **Current branch** and pick the branch from the pull request
   (after it is merged, just use **main** and click **Pull origin**).

## 2. Serve the Match place with Rojo

The match lives in the **Match** project file, not the default (Hub) one.

1. Go to your Rojo command window. If `rojo serve` is already running there, press
   **Ctrl + C** to stop it.
2. Run:

   ```
   rojo serve match.project.json
   ```

   Leave this window open.

## 3. Open a place and connect

1. In **Roblox Studio**, open a fresh **Baseplate** (File > New, or the Baseplate template).
   Later this will be your real Match place; for now any empty place works.
   The game removes the template's baseplate and spawn by itself and builds the island.
2. **Plugins** tab > **Rojo** > **Connect**. Click **Accept** if it asks.
3. Open the **Output** window (View > Output).

Tip: save this place to a file (**File > Save to File As...**, e.g. `RUSH-Match.rbxl`) so next
time you can open it and just click Connect.

## 4. Play alone

Press **Play**. In Output you should see lines like:

```
[RUSH] Match server starting (v0.1.0).
[RUSH] Map built with ... loot spots.
[RUSH] Match state: Warmup
```

What happens:

1. **Warm-up (15 seconds in Studio):** you stand on a floating island next to the main
   island. You only have the **Breaker** (a melee tool). Damage doesn't count yet.
2. **Drop:** you ride the yellow flyover across the island. Press **Space** (or the big
   **JUMP!** button) to jump. You glide down slowly; steer with **WASD**. If you don't jump,
   you're dropped at the end of the line.
3. **Loot:** walk up to glowing blocks and press **E** to pick them up. Weapons go in your
   hotbar (keys **1** to **8**), ammo goes into your pockets, heals stack. A gun you pick up
   for the first time comes with two magazines of spare ammo.
4. **Fight:** **click** to fire (hold for the Ranger Rifle), **R** to reload. With nothing
   selected (press the selected number again to put it away), **click** to punch; with the
   Breaker selected, click to swing it. **C** (or Ctrl) to crouch: slower, lower and steadier
   aim; jump to stand up. Five
   **practice dummies** stand in Old Town (in Studio only) so you can try the weapons alone.
   **Bots** (Studio only, 8 of them, `MatchConfig.Bots`) appear when the match goes Live, away from you. They wander between houses, move into the safe circle, fight you and each other, miss more and hit softer than a person, and drop their gun when they go down. You win once every bot is down.
   Press **Shift** for shift-lock if you prefer aiming with the camera.
5. **Storm:** the purple wall shrinks in 7 stages. The minimap (top right) shows the
   current circle in white and the next one in light blue. Outside the circle you lose
   health every second and the screen turns purple.
   In Studio the storm runs **4x faster** (about 5 minutes) so a test doesn't take 21 minutes.
6. **End:** when you're the last one standing (or, when testing alone, when the storm gets
   you) the results screen shows your placement, eliminations and the coins you would earn.
   After 15 seconds a new round starts by itself.

Press **Stop** to end the test.

## 5. Test with several players on your own PC

Studio can start a local server with a few fake players, each in its own window.

1. Go to the **Test** tab (called **Test** in the top ribbon).
2. In the **Clients and Servers** area, pick **Local Server**, set the number of players to
   **2** or **3**, and click **Start**.
3. Studio opens one **Server** window and one window per player. Click into a player's
   window to control that player. You can shoot each other after the drop.
4. To finish, click **Cleanup** (or **Stop**) in the Server window. This closes all the windows.

This is a good way to check eliminations, the kill feed, spectating and the winner screen.
More windows need more PC power; 2 or 3 is plenty.

## 6. Change the numbers

Every tunable number is in plain text files. Edit, save, and Rojo updates Studio right away.

| File | What's in it |
|------|--------------|
| `src/shared/MatchConfig.luau` | Warm-up time, flyover, glide speed, storm stages and speed-ups, Studio test speed, practice dummies |
| `src/shared/Items.luau` | Weapon damage, fire rate, magazine, reload, spread; heals; rarities; loot chances |
| `src/shared/MapLayout.luau` | Island size and where each named place is |

For example, to test real storm timing in Studio, set `StormSpeed` in `MatchConfig.luau`
from `4` to `1`.

---

## What's in this prototype

| Part | Details |
|------|---------|
| Island | Grey-box, about 560 m across: Old Town, Harbor, Haybrook Farm, Grit Quarry, Signal Hill (climbable tower), Megamart (two floors), Pinewood Camp, plus hills, trees, rocks and sheds |
| Weapons | Sparrow Pistol (light ammo), Ranger Rifle (medium ammo, automatic), Thumper Shotgun (shells), plus the Breaker melee tool everyone starts with |
| Rarity | Common, Uncommon, Rare, Epic. Higher rarity = a little more damage and faster reload |
| Loot | Floor loot in every building and place; busier places have more and better loot. Weapons come with matching ammo. 8 slots plus the Breaker. Holding an item and picking up a new one swaps them when you're full |
| Healing | 100 health, up to 100 shield. Bandages heal to 75 max, Shield Cells add 25 shield. Both take a few seconds |
| Storm | 7 stages from the design doc (21 minutes in total). If fewer players are alive than a stage's number (scaled to the match size), that stage runs a third faster |
| Match | Warm-up, flyover drop with gliding, eliminations with a kill feed, spectating after you're out, winner screen, then a new round |
| Safety | The server decides every hit, pickup, storm tick and elimination. Players' devices only send "I fired toward here" |

## Not in this prototype yet

- Real art, sounds and animations (grey boxes only; how the guns sit in your hand is rough)
- Duos (solo only for now)
- Hub, queue and teleporting back after a match (Phase 2)
- Saving coins (Phase 3). Coins are shown on the results screen but not kept
- Tuned mobile controls (tap to fire works, and there is a Reload button, but it needs a proper pass in Phase 4)
