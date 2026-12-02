# Bonuses

Files: `src/shared/Logic/Bonus.luau`, `src/shared/Logic/ParkourLayout.luau`, `src/shared/Config/Bonus.luau`,
`src/server/Services/BonusService.luau`, `src/server/Services/ParkourService.luau`, the handlers
`RequestBoostClick`, `RequestCollectDrop` and `RequestParkourReward`, `src/client/Controllers/BonusController.luau`, and
the Boost button in `src/client/UI/Screens/Hud.luau`. Specs: `tests/shared/Logic/Bonus.spec.luau`,
`tests/shared/Logic/ParkourLayout.spec.luau`. Decision: ADR 0024.

```luau
BonusService.collectDrop(player, dropId)   -- pays a touched drop if it is theirs, there and in reach
BonusService.click(player)                 -- one click on the boost meter
ParkourService.claim(player)               -- pays the parkour reward if at the finish and off cooldown
EconomyService.setBoost(player, 2, 30)     -- factory income x2 for 30 s
EconomyService.getBoost(player)            -- multiplier and server time it ends
```

## Cash drops

One drop at a time per plot, at a random spot at least `drops.inset` from the edges, 45 to 75 seconds after the last
was taken or vanished. The owner's client makes it glow through the machines (a Highlight) and takes it when the
character walks within `drops.reach`, since a drop can land inside a machine where a touch cannot reach it. It pays `drops.worthSeconds` (15) of income, at least `drops.minCash`, and vanishes after
`lifeSeconds` (30). Other players' drops are hidden on each client. Randomness: `Rng.stream("CashDrops")`.

## Boost

20 clicks fill the meter (`boost.clicks`), which starts a x2 boost for 30 seconds. After it ends the meter rests for
`boost.cooldownSeconds` (90) before it takes clicks again (ADR 0031); without the rest, steady clicking kept income
doubled all the time. Clicks during a boost or its cooldown are ignored. `BonusState` carries `readyAt`, the server
time the meter takes clicks again (`Bonus.boostReadyAt`). Only cash added as "factory" is multiplied. The HUD button
shows the meter, then the seconds left, then "Boost in 1:05" while it cools down.

The balance tool counts the boost and drops as `Bonus.activeIncome`: 1 + (multiplier - 1) x the share of time a boost
runs + `worthSeconds` / the average drop delay. Today 1.5.

## Parkour

Thirty 4-stud platforms spiral around the map's centre, 36 degrees and 3.5 studs up per step, radius 21 (about nine
studs edge to edge, near a default character's limit), to a 12-stud finish platform about 100 studs up. The reward is
5 minutes of income (`parkour.worthSeconds`), at least $50, once per `cooldownSeconds` (5 minutes), saved as `bonus.parkourClaimedAt`. The HUD line says when it is ready. Everyone
else on the server sees a message when someone finishes. `validate-config` checks each step is at most 6 studs up,
each gap at most 10 studs across, each turn of the spiral leaves 8 studs of headroom, and the course stays inside the
ring of plots.

**Climb timer (ADR 0025).** Ten times a second the server finds each character on the course
(`ParkourLayout.where`). Standing on the first platform holds the timer at zero, leaving it starts it, and dropping
to the ground stops it. The client tells the server on every finish, reward ready or not, and the server counts the
time to a tenth of a second. A faster best is saved in `bonus.parkourBest`, and the server's fastest climb since it
started is announced to everyone and shown on the leaderboard. A climb under `minSeconds` (15) is not believed, and a
timer older than `timerMaxSeconds` is dropped. The HUD's parkour line shows the running time mid-climb.

## Known traps

- The balance tool ignores bonuses, so real play runs faster than its report.
- The server trusts where the character is, as every Roblox server must; teleporting to the finish is limited only by
  the cooldown (backlog B-5).
