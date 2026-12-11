# Lobby, queue and teleport (Phase 2): how to test it

RUSH is now one experience with two places:

- **Hub** (the start place): the lobby. Your character stands on a stage. The **LOCKER** tab
  changes your outfit and Breaker look; the **HOME** tab has the big PLAY button, and once
  you're queued it shows how many players are in the queue and when the match starts.
- **Match**: the battle royale. The queue makes a private match server, sends the group
  there together, and everyone comes back to the hub when the match ends.

Roblox only allows teleports in the **published** game, not in Studio's Play test.
So there are two kinds of test: a quick one in Studio, and the real one in the published game.

---

## Quick test in Studio (lobby only)

> **Use one Studio place for each project.** Rojo adds scripts but never removes scripts from
> a project you connected earlier. If a place was connected to the Match (34873) before,
> it still has the match scripts, and you'd see the minimap and health bar in the lobby.
> Always start the lobby test from a **fresh Baseplate**.

1. Make sure a Rojo window is serving the **Hub** on port **34872** (`rojo serve`).
2. In Studio, open a fresh **Baseplate**, then **Plugins > Rojo**, set the port to **34872**,
   and click **Connect**.
3. Press **Play**. You see your character on a stage with the HOME and LOCKER tabs.
4. Try the **LOCKER**: click outfits and Breaker skins and watch your character change.
5. Go back to **HOME** and press **PLAY**. The queue panel shows the player count and a
   countdown. When it reaches 0 you see "Match found! ... Teleports only work in the
   published game". That means the queue works.

## One-time setup: publish both places

You only do this once. It takes about 10 minutes.

### 1. Publish the Hub as the experience

1. Open the Studio place that is connected to the Hub (port **34872**) from the quick test.
2. Click **File > Publish to Roblox**. Choose **Create new experience**, name it **RUSH**,
   and click **Create**. This place is now the experience's **start place**.

### 2. Add the Match place

1. Open **View > Asset Manager** (in newer Studio: the **Window** menu).
2. Open the **Places** folder. Right-click in empty space and choose **Add New Place**.
3. Double-click the new place to open it. A second Studio window opens.
4. In that window: **Plugins > Rojo**, set the port to **34873**, and click **Connect**.
   The island code loads in.
5. Click **File > Publish to Roblox**. It saves into that place, inside RUSH.

You don't need to copy any place IDs: the game finds the other place by itself.

### 3. Turn on what the queue needs

In the **Hub** window: **Home > Game Settings > Security**, turn on
**Enable Studio Access to API Services**, and click **Save**.
(The queue uses Roblox's shared memory service. This switch lets Studio reach it too.)

## The real test (in the published game)

1. Go to your RUSH experience page on roblox.com (or **File > Game Settings > Basic Info**
   to find it) and press **Play**.
2. You arrive in the lobby. Pick a look in the **LOCKER** if you like, then press **PLAY**.
3. After the countdown, you're sent to the Match wearing your Locker picks. The warm-up starts when you arrive.
4. Play the match. When it ends (or after you're eliminated, with **Back to hub**), you're
   sent back to the lobby.

To test with a friend: both press PLAY in the lobby within the countdown, and you land in the
same match.

## After code changes

Rojo changes what's in Studio, but the published game only changes when you publish again.
After an update, open each place in Studio, check Rojo is connected (Hub on **34872**,
Match on **34873**), and click **File > Publish to Roblox** in each one.

---

## How it works

| Step | What happens |
|------|--------------|
| Join queue | Your entry goes into a shared list every hub server can read (MemoryStore). It vanishes by itself after 90 seconds if your hub server stops refreshing it. |
| Matchmaker | One hub server at a time holds a short lock and checks the list every 3 seconds. |
| Start a match | When 50 are waiting, or `FillSeconds` passed since the first one joined and at least `MinPlayers` are waiting, it reserves a private Match server and tells every hub server who goes (MessagingService). |
| Teleport | Each hub server sends its own players into that match together, with retries. |
| In the match | The warm-up starts as soon as the first player arrives, so the others load in during it. Players who join late spectate. |
| Going home | Eliminated players can press **Back to hub**. When the match ends, everyone is sent back after the results screen. |

Queue settings are in `src/shared/Config.luau` under `Queue`. They are set for testing now
(`MinPlayers = 1`, `FillSeconds = 20`). The design doc's launch values are 12 and 60.

## Not in this phase

- Duos (the queue is Solo only for now)
- Saving coins, stats and your Locker picks (Phase 3)
- Real outfit art (the Locker has simple colour styles for now)
