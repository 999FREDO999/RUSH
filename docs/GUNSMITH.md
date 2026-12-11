# Gunsmith

Players set up attachments for each gun type in the lobby (Locker > GUNSMITH). In a match,
every gun of that type they pick up gets their build. Guns are still looted.

- Tuning lives in `src/shared/Gunsmith.luau`: the attachments and what they change
  (`Effects` multiply the numbers in `Items.Defs`), the mastery level that unlocks each one,
  and its coin price for unlocking it early.
- Every attachment is a trade-off, and none changes damage.
- Mastery: +1 point per elimination with that gun type, and +3 for each gun type you're
  holding when you win. Levels are in `Gunsmith.MasteryLevels`.
- Saved in PlayerData as `Builds`, `Mastery` and `GunUnlocks`. The lobby publishes them as
  the player attributes `GunBuilds`, `GunMastery` and `GunUnlocks` (JSON).
- In a match, the gun Tool gets the attribute `Build` (for example "LongBarrel,ExtendedMag"),
  and `Gunsmith.defFor(tool)` gives its numbers with the build applied.
