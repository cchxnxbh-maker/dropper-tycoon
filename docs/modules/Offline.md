# Offline earnings

Files: `src/shared/Config/Economy.luau` (`offline`), `src/shared/Logic/Offline.luau`,
`src/shared/Config/Perks/LongerOffline.luau`, `src/shared/Config/Perks/BetterOfflineRate.luau`,
`src/server/Services/OfflineService.luau`, `src/server/DevCommands/TestOffline.luau`, and on the client
`Controllers/OfflineController`, `UI/Screens/Offline`. Spec: `tests/shared/Logic/Offline.spec.luau`. Decisions:
ADR 0009 (the rule), ADR 0010 (the perks), ADR 0029 (how it is built).

```luau
local rate = Offline.incomeRate(save.factory, effects, Config)        -- the saved factory's cash per second
local away = Offline.away(save.offline.lastSeen, os.time())           -- 0 when never seen
local payout = Offline.payout(away, rate, Config.Economy.offline, effects)
-- payout.amount, payout.away, payout.paidSeconds, payout.capSeconds, payout.share
```

## The rule

Pay = income rate x away time (up to the cap) x the rate. Base cap `capHours` 2, base rate `rate` 0.5. The Longer
Offline perk multiplies the cap (x2, x3, x4: 4, 6, 8 hours) and Better Offline Rate the rate (x1.3, x1.6: 65%, 80%),
never above 100%. Absences under `minSeconds` (60) pay nothing. The income rate comes from the saved machines, levels
and perk effects, through the same `FactorySim` FactoryService runs; golden items count as their average, the clicker
boost and bonuses not at all.

## How it is paid once

`offline.lastSeen` in the save (schema version 8) holds when the player was last seen playing. OfflineService:

1. When the save loads: works out the payout, saves `lastSeen = now`, then adds the cash (reason `"offline"`, which
   counts as earned) and sends `OfflinePaid`. All in one frame, without yielding.
2. Every `stampSeconds` (30) while playing, and when the session stops: saves `lastSeen = now`. Only for players whose
   return was settled; an unsettled player is settled on the next stamp instead.

A save migrated from version 7 has `lastSeen` 0, which pays nothing; the next return pays.

## The screen

`OfflinePaid { amount, away, paidSeconds, capSeconds, share }` opens the welcome-back panel: "Welcome back!", the cash
in big green text (up to `Art.ui.textSizeBig`), "You were away 3h 12m", "Pays up to 2h at 50%", and a "Back to
work!" button that closes it. The cash is already paid when it appears. Text lives in `Strings.Offline`.

## Testing in Studio

- Dev panel **Test away pay** pays as if away `devAwaySeconds` (3 hours), so the screen and the cap show at once.
  It does not change `lastSeen`. Studio and the Dev place only.
- A real return needs saves that survive: play on the Dev place (or Studio with API access on the Dev place), leave,
  wait over a minute, rejoin.
