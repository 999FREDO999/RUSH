# Store, Locker and saving

## What's in it
- **Coins** are earned in matches: `Config.Economy.PlayCoins` for playing, plus `EliminationCoins` per elimination, plus `WinCoins` for winning, plus a small bonus for the top 10 or top 25. They're saved as soon as you're out or you win.
- **Rush Points (RP)** are bought with Robux. They buy premium items, or swap for coins (`CoinPacks`).
- **Store:** 6 items a day, the same on every server, changing at midnight UTC. Prices are on each item in `src/shared/Cosmetics.luau` (`Price` = coins, `PricePoints` = RP, neither = free for everyone).
- **Locker:** shows only what you own. Your Outfit, Backpack, Gun skin and Breaker are saved and go with you into every match.

Everything only changes looks, never how you play.

## Saving in Studio
Saving needs **Home > Game Settings > Security > Enable Studio Access to API Services**, which only works once the place is published. Without it, everything still works but resets when you stop. In Studio, a new player starts with 2000 coins and 500 RP for testing (`StudioStarterCoins` / `StudioStarterPoints`).

## Selling Rush Points (after publishing)
1. Go to the Creator Dashboard, then your experience, then **Monetization > Developer Products**.
2. Make one product per pack in `Config.Economy.PointPacks` (250, 600 and 1300 RP), and set its Robux price.
3. Put each product's ID in its `ProductId`. Claude can do this step for you.

Until then, the RP buttons say the packs aren't set up yet.
