# 0031. Economy rebalance: count the bonuses, cool down the boost, fewer and dearer levels

- **Status:** Proposed
- **Date:** 2026-12-02
- **Decided by:** Daniel's playtest (2026-12-02) found the game "too fast, always something to buy". The fix is
  Claude's recommendation, waiting for Daniel's playtest and go-ahead. Every number is a starting value.

## Context

The balance tool (ADR 0022, ADR 0023) plays a player who earns from the factory alone. The active bonuses (ADR 0024)
came later and were never counted: a cash drop worth 20 seconds of income every 15 to 30 seconds adds about 90%, and
the boost had no wait after it, so steady clicking kept income doubled all the time. A real active player earned about
2.8 times what the tool assumed, so the 16-minute first rebirth was really 6 minutes.

The tool also showed the second cause. With 10 levels per machine at 1.6 times the price each, it bought 190 things in
14 minutes, one every 4.5 seconds (every 1.6 seconds at real income). The green arrow was never off. And income grew
faster than prices late on: the last eight machines came 10 to 20 seconds apart.

## Decision

1. **The balance tool plays an active player.** `Balance.play` multiplies income by `Logic/Bonus.activeIncome`:
   1 + (boost multiplier - 1) x the share of time a boost can run + drop `worthSeconds` / the average drop delay.
   Parkour and goal rewards stay out, since not every player climbs. Today 1.5.
2. **The boost cools down.** `Bonus.boost.cooldownSeconds` (90): after a 30-second boost the meter takes no clicks for
   90 seconds, so it runs a quarter of the time. `BonusState` gains `readyAt`; the HUD button says "Boost in 1:05".
3. **Cash drops are rarer and smaller.** Every 45 to 75 seconds (was 15 to 30), worth 15 seconds of income (was 20):
   a quarter more income for a player who takes them all.
4. **Fewer, dearer, stronger levels.** `Economy.levels.maxLevel` 5 (was 10), `priceGrowth` 2.5 (was 1.6). Each level
   adds twice as much (droppers +100% of base value, upgraders and collectors +0.2), so a top-level machine pays about
   what it did at level 10. Level 2 costs about 60% of the machine (was 30%). `Levels.defs` counts a saved level above
   the top as the top, so old saves need no migration and lose nothing they could still see.
5. **New machine prices.** Fitted with the balance tool so a new machine comes about every 30 seconds early and every
   50 seconds late, instead of speeding up. The Mega Collector now costs $72M (was $3M).
6. **A new pacing target.** `Economy.pacing.minAverageWaitSeconds` (7): `lune run balance` fails if purchases come
   more often than that on average, so the economy cannot drift back to "always something to buy". This adds a check;
   no check is weakened.

Result in the balance tool: 99 purchases, one every 8.4 seconds, longest wait 32 seconds, every machine in 13:54, first
rebirth at 16:09 with 22 points, later cycles about 10 minutes.

## Alternatives considered

- **Only raise prices.** Keeps ten cheap levels per machine, so purchases stay a few seconds apart however high the
  prices go.
- **Make the boost weaker instead of adding a cooldown.** Any boost with no wait is permanent for a player who keeps
  clicking, so it only moves the base rate.
- **Leave the tool alone and tune by playtest.** The tool would keep passing a game that plays three times too fast.

## Consequences

- Real play should now take about as long as the tool says. Walking and missed drops make it a little slower.
- Players see the green arrow far less: there is a reason to save up.
- Goal rewards and HeadStart cash keep their numbers; they are now worth relatively less late in a cycle.
- `Levels.defs` takes an optional `maxLevel`; FactoryService, FactoryMirror and Offline pass it.
