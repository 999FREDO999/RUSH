# Gunsmith

Players set up attachments for each gun type in the lobby (Locker > GUNSMITH). In a match,
every gun of that type they pick up gets their build. Guns are still looted.

- Tuning lives in `src/shared/Gunsmith.luau`: the attachments and what they change
  (`Effects` multiply the numbers in `Items.Defs`), the gun level (Gun XP) that unlocks each one,
  and its coin price for unlocking it early.
- Every attachment is a trade-off, and none changes damage.
- Gun XP (called mastery in the code): +100 per elimination with that gun type, and +300 for
  each gun type you're holding when you win. 20 gun levels in `Gunsmith.MasteryLevels`; the
  attachments unlock free at levels 3, 5, 7, 10, 13 and 16 (or earlier with coins).
- Gunsmith preview: tap any attachment card to try it on the bench gun (owned or not). The
  stats card shows the previewed build, each part's pluses (green) and minuses (red), and the
  total coins to buy every previewed part, with Buy all (remote `BuyAttachments`) and Reset.
- Saved in PlayerData as `Builds`, `Mastery` and `GunUnlocks`. The lobby publishes them as
  the player attributes `GunBuilds`, `GunMastery` and `GunUnlocks` (JSON).
- In a match, the gun Tool gets the attribute `Build` (for example "LongBarrel,ExtendedMag"),
  and `Gunsmith.defFor(tool)` gives its numbers with the build applied.
