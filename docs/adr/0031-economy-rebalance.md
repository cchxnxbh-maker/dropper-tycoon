# 0031. Economy rebalance: count the bonuses, cool down the boost, three dear levels, small early rewards

- **Status:** Accepted
- **Date:** 2026-12-02
- **Decided by:** Daniel's playtest (2026-12-02) found the game "too fast, always something to buy". The fix is
  Claude's recommendation, accepted by Daniel after his playtest (2026-12-05). Every number is a starting value.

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
4. **Fewer, dearer, stronger levels.** `Economy.levels.maxLevel` 3 (was 10), `priceGrowth` 3 (was 1.6). Each level
   adds four times as much as before (droppers +200% of base value, upgraders and collectors +0.4), so a top-level
   machine pays about what it did at level 10. Level 2 costs as much as the machine (was 30%; see 10 for the later
   change). `Levels.defs` counts a
   saved level above the top as the top, so old saves need no migration.
5. **New machine prices.** Fitted with the balance tool so a new machine comes about every 45 seconds from the first
   minute to the last, instead of speeding up. The Copper Dropper costs $120 (was $27), the Mega Collector $200M (was
   $3M).
6. **Small early reward floors.** Goal and daily rewards pay some seconds of income with a cash floor. The early floors
   paid for several machines at once (day 1 of the streak paid $100 five seconds after joining, enough for a Washer).
   They are now about a fifth: day 1 pays $20, early goals $10 to $100. The goals for three machines and a first level
   keep $10, which pays for the tutorial's upgrade step.
7. **A new pacing target.** `Economy.pacing.minAverageWaitSeconds` (14): `lune run balance` fails if purchases come
   more often than that on average, so the economy cannot drift back to "always something to buy". This adds a check;
   no check is weakened.

8. **The balance tool pays goal rewards, and they are smaller.** Daniel's third playtest: "the money received is way
   more than the per second shown". The factory sim and the shown rate agree (checked over 5 minutes of play), but
   19 goals each paid 20 to 90 seconds of income, which the tool never counted: with them, tier 1 took 11 minutes,
   not 17. `Balance.play` now pays them as GoalService does (`Engagement` in its inputs; `goalsDone` carried across
   rebirths), rewards are 5 to 20 seconds of income with floors cut to a fifth, and machine prices rose 10%.
9. **The HUD rate shows the boost.** While a boost runs the line under the cash reads "+$1.2K/s (x2)", the rate
   already doubled, so it matches how fast the counter climbs.

10. **Dearer levels (2026-12-05).** Daniel asked for the next levels to cost more. Level 2 now costs twice the
    machine (level 3 six times), and each level adds a fifth more (droppers +240%, arches and bins +0.48), so buying a
    level is a real decision and pacing holds. The free Coal Dropper and furnace keep their cheap levels for the
    tutorial.
11. **The cash counter no longer jumps back.** Daniel saw cash go down now and then with no purchase. The client
    predicted from a step worked out from the sync's time, but the server's steps run unevenly, so items were counted
    twice until the next sync took them back. `CashSync` now carries `tick`, the step its cash counts up to, and the
    client predicts from it.

**Second pass (same day).** A first version with 5 levels at 2.5x (a purchase every 8 seconds, early game barely
slower) still had "always something to buy" in Daniel's playtest. This version has 3 levels, slower first minutes and
the small reward floors.

Result in the balance tool, goals included: 63 purchases, one every 16 seconds, longest wait 36 seconds, every machine
in 17:05, first rebirth at 17:21 with 25 points.

## Alternatives considered

- **Only raise prices.** Keeps ten cheap levels per machine, so purchases stay a few seconds apart however high the
  prices go.
- **Make the boost weaker instead of adding a cooldown.** Any boost with no wait is permanent for a player who keeps
  clicking, so it only moves the base rate.
- **Leave the tool alone and tune by playtest.** The tool would keep passing a game that plays three times too fast.

## Consequences

- Real play should now take about as long as the tool says. Walking and missed drops make it a little slower.
- Players see the green arrow far less: there is a reason to save up.
- HeadStart cash keeps its numbers. The FortyLevels goal needs 40 of the 42 levels there now are.
- The tutorial's last step (Copper Dropper) is now a real save-up of about 40 seconds.
- `Levels.defs` takes an optional `maxLevel`; FactoryService, FactoryMirror and Offline pass it.
