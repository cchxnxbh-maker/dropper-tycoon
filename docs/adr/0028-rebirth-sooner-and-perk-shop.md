# 0028. Rebirth sooner, a five-perk shop, and how perks reach the game

- **Status:** Accepted
- **Date:** 2026-12-01
- **Decided by:** Daniel asked for rebirth sooner, at about 15 to 20 minutes (2026-11-28 engagement notes, confirmed
  2026-12-01). The details are Claude's recommendation, accepted by Daniel after his playtest (2026-12-01).

## Context

ADR 0010 set the prestige rules: rebirth unlocks once a cycle has earned 1,000,000 cash, aimed at about 45 minutes,
with 8 perks. Since then the levels and the winding belt (ADR 0023) made tier 1 much faster: every machine is bought
in about 14.5 minutes of the balance tool, and income grows about tenfold every minute near the end, so 1,000,000 cash
now arrives after about 12 minutes. Daniel asked for the first rebirth at about 15 to 20 minutes. Two of the eight
perks change offline earnings, which are not built yet (M2 feature 3), and one unlocks tier 3, which has no machines
yet.

## Decision

1. **Unlock.** A rebirth is allowed once the current cycle has earned `Economy.rebirth.unlockCash` = 2,000,000,000.
   That is a couple of minutes of level buying after the last tier 1 machine: 16.5 minutes in the balance tool, which
   counts no walking time. Every amount added to cash counts as earned (factory, drops, parkour, goals, the daily
   reward), except a refund. This supersedes the 45-minute target and the 1,000,000 unlock of ADR 0010.
2. **Points.** The formula stays: `totalPoints = floor(pointScale * sqrt(lifetimeCash / pointUnit))`, a rebirth pays
   the difference from points already awarded, times Point Booster, rounded down. `pointUnit` moves from 1,000,000 to
   400,000,000 (a fifth of the unlock), so the first rebirth pays about 22 points, as ADR 0010 meant it to buy one or
   two perks. Many short cycles never pay more than one long cycle that earns the same.
3. **Perks now: five of the eight**, with ADR 0010's costs and values: Income Boost (5 levels), Faster Droppers (3),
   Head Start (2), Bargain Builder (2, needs Income Boost 2) and Point Booster (2, needs Income Boost 2). Each is a
   file in `Config/Perks/` with an `effect`, a value and a cost per level, and an optional requirement. Longer Offline
   and Better Offline Rate join with the offline earnings screen, and Unlock Tier 3 joins with tier 3 machines. Bargain
   Builder discounts machine levels as well as machines.
4. **How perks reach the game.** `Logic/Perks.effects` turns perk levels into five numbers. The income multiplier and
   the dropper speed enter `FactorySim` itself, as options, so the server, the client's mirror (the cash counter) and
   the balance tool all pay exactly the same; `FactoryState` carries both to the client. The clicker boost stays in
   EconomyService. The discount goes into the price rules (`Levels.withDiscount`) used by PurchaseService, the pads
   and the balance tool.
5. **What a rebirth does.** PrestigeService checks the unlock, pays the points, and EconomyService starts a new cycle
   (cash becomes the Head Start amount, the cycle's earnings 0). Then `PrestigeService.reborn` fires and
   PurchaseService takes every machine and level away. All of this happens in one frame without yielding, so a save
   never holds half a rebirth. Kept: points, perks, lifetime earnings, rebirth count, goals done, the daily streak,
   the parkour best and a running clicker boost.
6. **Save schema version 7** adds `economy.earned`, `economy.lifetime` and a `prestige` section (`points`, `awarded`,
   `rebirths`, `perks`). Migration `v007_rebirth` starts both earnings at the cash the player holds, the least they
   can have earned.
7. **The screen.** A Rebirth button beside Boost, whose meter fills on a log scale (income grows exponentially, so a
   plain share would sit at 0% most of the cycle), opens a panel with the rebirth button and the perk shop. Rebirth
   needs two presses within four seconds. New remotes: `RequestRebirth`, `RequestBuyPerk`, `PrestigeState`, `Reborn`,
   `PerkBought`, `PerkRefused`; `CashSync` gains `earned` and `lifetime`.
8. **The guard.** `lune run balance` also plays `Economy.rebirth.cycles` (10) cycles in a row, rebirthing as soon as
   allowed and buying the cheapest perks, and fails when the first rebirth unlocks outside `firstMinutes` (15 to 20),
   any cycle never unlocks, or any cycle reaches `Economy.maxCash`. Today: 16.5 minutes, then 6.5 to 8.7.
9. Two dev panel buttons: **Unlock rebirth** adds the unlock cash, **Reset prestige** clears points, perks and
   rebirths.

## Alternatives considered

- **Unlock on owning the last tier 1 machine.** Clear to explain, but it ties rebirth to one machine and stops working
  when tier 2 arrives. A cash target scales.
- **Keep `pointUnit` at 1,000,000.** The first rebirth would pay about 450 points and buy most of the shop at once.
- **Perk multipliers inside EconomyService.add.** Simpler on the server, but the client's cash prediction and the
  balance tool would not see them, and the counter would snap on every update.
- **All eight perks now.** Three of them would cost points and do nothing until their systems exist.

## Consequences

- Every number is a starting value for the balance pass, as in ADR 0010. Changing one is a `data:` commit.
- Perk IDs are saved with their levels: a perk can be added, reordered or repriced, never renamed.
- The balance tool still ignores walking and bonuses, so real play differs a little in both directions.
