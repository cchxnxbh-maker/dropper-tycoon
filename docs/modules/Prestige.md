# Rebirth and perks

Files: `src/server/Services/PrestigeService.luau`, `src/shared/Logic/Prestige.luau`, `src/shared/Logic/Perks.luau`,
`src/shared/Logic/RebirthBalance.luau`, `src/shared/Config/Perks/` (one file per perk), `Config/Economy.luau`
(`rebirth`), `Config/Strings.luau` (`Perks`, `Rebirth`), `src/server/Net/Handlers/RequestRebirth.luau`,
`src/server/Net/Handlers/RequestBuyPerk.luau`, `src/server/DevCommands/FillRebirth.luau`,
`src/server/DevCommands/ResetPrestige.luau`, `src/client/Controllers/RebirthController.luau`,
`src/client/UI/Screens/Rebirth.luau`. Specs: `tests/shared/Logic/Prestige.spec.luau`,
`tests/shared/Logic/Perks.spec.luau`, `tests/shared/Logic/RebirthBalance.spec.luau`. Decisions: ADR 0010 (rules,
Claude's recommendations accepted by Daniel), ADR 0028 (rebirth sooner, five perks, how perks reach the game).

```luau
PrestigeService.tryRebirth(player)        -- nil when done, else "locked" | "failed"
PrestigeService.tryBuyPerk(player, id)    -- nil when bought, else a Perks.Reason or "failed"
PrestigeService.effects(player)           -- { income, dropperSpeed, startCash, discount, points }
PrestigeService.reset(player)             -- dev panel only
PrestigeService.reborn                    -- signal: (player), after points are paid and cash reset
PrestigeService.perksChanged              -- signal: (player), after a perk level is bought or reset

Prestige.unlocked(earned, rules)          -- earned this cycle >= Economy.rebirth.unlockCash
Prestige.gain(lifetime, awarded, booster, rules)
Perks.effects(levels, Config.Perks)       -- what owned perks add up to
Perks.check(id, levels, points, Config.Perks) -- nil, or "unknown" | "maxLevel" | "locked" | "notEnoughPoints"
```

## A rebirth

1. EconomyService counts every amount added to cash, except refunds, as earned this cycle and in all.
2. Once this cycle has earned `Economy.rebirth.unlockCash` ($2B, about 16.5 minutes in the balance tool), the HUD's
   Rebirth button says how many points a rebirth pays. Before that its meter fills on a log scale.
3. The player opens the screen and presses Rebirth twice within four seconds. The client sends `RequestRebirth {}`.
4. PrestigeService checks the unlock, works out the points (`Prestige.gain`: floor(10 * sqrt(lifetime / $400M)) in
   all, minus points already awarded, times Point Booster, rounded down) and saves them.
5. EconomyService starts a new cycle: cash becomes the Head Start amount, the cycle's earnings 0.
6. `reborn` fires; PurchaseService takes every machine and level away and sets the plot up from nothing.
7. The client gets `Reborn { points }` (a HUD message) and `PrestigeState`.

Kept: points, perks, lifetime earnings, rebirth count, goals done, the daily streak, the parkour best and a running
clicker boost.

## Perks

Each perk is a file in `Config/Perks/` with an `order` in the shop, an `effect`, one value and one cost per level, and
an optional requirement on another perk's level. Its name and info line are in `Strings.Perks`; the info line holds a `{value}`, and the shop shows it for the next level ("Next: Start with $25K"), or for the top level once maxed (`Perks.shown`). `validate-config`
checks the costs match the values, the requirement exists and is reachable, and the strings are there.

| Effect | What the value does | Where it applies |
| --- | --- | --- |
| `income` | Multiplies every item's value | `FactorySim` option, on the server, the client mirror and the balance tool |
| `dropperSpeed` | Multiplies every dropper's interval | Same |
| `startCash` | Cash each new cycle starts with | `EconomyService.startCycle` |
| `discount` | Multiplies machine and level prices | `Levels.withDiscount`, in PurchaseService, the pads and the balance tool |
| `points` | Multiplies the points a rebirth pays | `Prestige.gain` |
| `offlineCap` | Multiplies the offline cap in hours | `Offline.limits`, in OfflineService (ADR 0029) |
| `offlineRate` | Multiplies the offline rate (never above 100%) | Same |

Perks with the same effect multiply, except `startCash`, which adds. Buying a perk sends `RequestBuyPerk { perkId }`;
PrestigeService checks `Perks.check`, spends the points, saves the level and fires `perksChanged`, on which
FactoryService rebuilds the sim with the new income and speed.

Today's seven: Income Boost, Faster Droppers, Head Start, Bargain Builder (needs Income Boost 2), Point Booster (needs
Income Boost 2), Longer Offline and Better Offline Rate (needs Longer Offline 1, ADR 0029). Unlock Tier 3 joins with
tier 3. The shop shows the offline perks as the hours and the rate the player gets (`Perks.shown` with
`Economy.offline`).

## The guard

`lune run balance` plays `Economy.rebirth.cycles` (10) cycles in a row: each starts fresh with the perks bought so
far, rebirths the moment it is allowed, and spends the points on the cheapest perks. It fails when the first rebirth
unlocks outside `Economy.rebirth.firstMinutes` (15 to 20), when a cycle never unlocks, or when a cycle reaches
`Economy.maxCash`.

## Testing in Studio

The dev panel's **Unlock rebirth** adds the unlock cash, so the Rebirth button is ready at once. **Reset prestige**
clears points, perks and rebirths. **Reset factory** keeps prestige.
