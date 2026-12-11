# RUSH setup guide (for beginners)

This gets the RUSH code from GitHub into Roblox Studio, and keeps it updated
automatically. You only do Part 1 to Part 4 **once**. After that, the everyday
routine is Part 6.

Everything here is **free**. It takes about 15 minutes the first time.
Steps are written for **Windows**; Mac notes are included where things differ.

---

## Part 1: Install the apps

1. **Roblox Studio**: you probably have it already. If not: https://create.roblox.com
   and click *Start Creating*.
2. **GitHub Desktop**: https://desktop.github.com. Install it and sign in with your
   GitHub account (the one that owns the RUSH repo).

## Part 2: Download the RUSH code (clone)

1. Open **GitHub Desktop**.
2. Click **File > Clone repository**.
3. Pick the **GitHub.com** tab, select **999FREDO999/RUSH**, and choose where to save it
   (the default, `Documents\GitHub\RUSH`, is fine).
4. Click **Clone**.

You now have a `RUSH` folder on your computer with all the code in it.

## Part 3: Install Rojo (the sync tool)

We install Rojo with a small helper called **Rokit**, so you always get the exact
version this project uses.

1. Open **PowerShell** (press the Windows key, type `PowerShell`, press Enter).
2. Paste this line and press Enter. It installs Rokit:

   ```powershell
   Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
   ```

   *Mac:* open **Terminal** and run
   `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`

3. **Close PowerShell and open a new one** (so it notices Rokit).
4. Go back to **GitHub Desktop** and click **Repository > Open in Command Prompt**
   (on Mac: **Repository > Open in Terminal**). A window opens already inside the RUSH folder.
5. In that window, run:

   ```
   rokit install
   ```

   If it asks whether you trust `rojo-rbx/rojo`, answer **yes**.
6. Check it worked:

   ```
   rojo --version
   ```

   It should print `Rojo 7.7.1`.

## Part 4: Install the Rojo plugin in Studio

In the same window, run:

```
rojo plugin install
```

Then **restart Roblox Studio** if it was open. You should see a **Rojo** button under the
**Plugins** tab. (This puts the plugin version that matches your Rojo exactly. You can also
get "Rojo" from the Creator Store, but the command above avoids version mismatches.)

## Part 5: Connect and test (the "hello world" check)

1. In the command window from Part 3 (inside the RUSH folder), run:

   ```
   rojo serve
   ```

   Leave this window **open**. It should say something like
   `Rojo server listening on port 34872`. Closing it stops syncing.
2. Open **Roblox Studio** and open a place. For the very first test, a fresh
   **Baseplate** is fine. (Later this will be your published Hub place.)
3. Go to the **Plugins** tab, click **Rojo**, then click **Connect**.
   If Rojo shows a list of changes and asks you to accept, click **Accept**.
4. Open the **Output** window: **View > Output** (or the *Window* menu in newer Studio).
5. Press **Play**.

You should see these lines in Output:

```
[RUSH] Hub server is running (v0.0.1). Rojo sync works!
[RUSH] Hub client loaded for YourName.
```

If you see them, everything works. 🎉 You'll also see new folders named `Hub` in
**ServerScriptService** and **StarterPlayer > StarterPlayerScripts**, and `Shared` in
**ReplicatedStorage**. Those come from the files on GitHub.

## Part 6: Everyday routine (getting new changes)

When new code has been added to GitHub (for example after a pull request is merged):

1. Open **GitHub Desktop**, make sure *Current repository* is **RUSH**.
2. Click **Fetch origin**, then **Pull origin** if it appears.
3. Make sure `rojo serve` is running (Part 5, step 1) and Studio is connected.
4. Studio updates by itself. Press **Play** to test.

**Want to try a pull request before it's merged?** In GitHub Desktop, click
**Current branch** and pick the branch named in the pull request. Studio updates to
that version. Switch back to **main** when you're done.

## Golden rules

- **Change code in the files, not in Studio.** Scripts that came from Rojo get replaced
  the next time the files change, so edits made inside Studio to those scripts are lost.
- **Build the world in Studio.** Maps, parts, lighting and models you place by hand are
  *not* in GitHub; save them with **File > Publish to Roblox** as usual.
- **Keep the `rojo serve` window open** while you work. Close it when you're done.

## The two places (later)

RUSH has a **Hub** place and a **Match** place in one experience. When we get there:

1. Publish your Hub place as a new experience (**File > Publish to Roblox**). This is the
   *start place*.
2. In Studio's **Asset Manager > Places**, right-click and **Add New Place**. That is the
   Match place. Open it in Studio.
3. To sync the Match place, run this instead of plain `rojo serve`:

   ```
   rojo serve match.project.json
   ```

   Connect to it from the Match place in Studio the same way.
   (Hub and Match can't both use the same port at once; to run both together, add
   `--port 34873` to the match command and set that port in the Rojo plugin.)
4. Put both place IDs into `src/shared/Config.luau` so the game knows where to
   teleport players.

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `rokit` or `rojo` is "not recognized" | Close the window and open a new one. Still broken? Rerun the Rokit install line in Part 3. |
| Plugin says it can't connect | Is the `rojo serve` window still open? Did it print a port other than 34872? Type that port in the plugin. |
| Plugin and server version mismatch | Run `rojo plugin install` again and restart Studio. |
| Nothing in Output | Make sure Output is open (View > Output) and you pressed **Play**, not just opened the place. |
| Pulled changes don't show up | Check `rojo serve` is running and the plugin says *Connected*. Disconnect and Connect again. |
