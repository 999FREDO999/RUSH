# Store, Locker and saving

## What's in it
- **Coins** are earned in matches: `Config.Economy.PlayCoins` for playing, plus `EliminationCoins` per elimination, plus `WinCoins` for winning, plus a small bonus for the top 10 or top 25. They can also be bought with Robux (`CoinPacks`). They're saved as soon as you're out or you win.
- **Rush Points (RP)** are only bought with Robux (`PointPacks`). They buy premium items.
- **XP and levels:** XP is earned in matches for finishing, eliminations, placement (top 25 / 10 / 5) and winning (`Config.Progression`). It fills the level bar in the lobby's top bar. Levels don't buy anything yet; level rewards can come later.
- **Store:** one section per slot (Outfits, Backpacks, Melee camos, Gun camos) with `Cosmetics.ShopPerCategory` items each per day (3), the same on every server, changing at midnight UTC. Each section works through every item in a shuffled order before any item comes back (a cycle), and each cycle is shuffled again, so nothing is gone for good and the order is never the same. Adding items makes the cycle longer. Below them: Get Rush Points and Get Coins (Robux packs). Owned items show Equip / Unequip. Every Store item has a `Rarity` (Uncommon, Rare, Epic, Legendary) in `src/shared/Cosmetics.luau`, and the rarity sets the price from the `Cosmetics.Prices` table: Uncommon to Epic cost coins, Legendary costs RP. Items with no rarity are free for everyone. Cards are outlined in the rarity's colour.
- **Locker:** shows only what you own. Your Outfit, Backpack, Gun skin and Breaker are saved and go with you into every match.

- **Lockpicks:** bought one at a time for coins or RP (`Config.Economy.Lockpick`), saved as `Lockpicks` (up to `MaxOwned`). Matches spend them with `PlayerData.spendLockpickAsync` (max 3 per match, found ones first). Lockpicks found in a match are only for that match.

Every look only changes how you look, never how you play. Lockpicks are the one Store item that does something in a match.

## Saving in Studio
Saving needs **Home > Game Settings > Security > Enable Studio Access to API Services**, which only works once the place is published. Without it, everything still works but resets when you stop. In Studio, a new player starts with 2000 coins and 500 RP for testing (`StudioStarterCoins` / `StudioStarterPoints`).

## Selling Rush Points and coins (after publishing)
1. Go to the Creator Dashboard, then your experience, then **Monetization > Developer Products**.
2. Make one product per pack: six in `Config.Economy.PointPacks` (100 to 6000 RP) and six in `Config.Economy.CoinPacks` (400 to 25000 coins), plus one for the Feature of the Week set (`Config.Economy.WeeklySetPack`, R$ 399; the same product always gives that week's set), 13 in all. Set each one's Robux price.
3. Put each product's ID in its `ProductId`. Claude can do this step for you.

Until then, the Robux buttons say the packs aren't set up yet.
