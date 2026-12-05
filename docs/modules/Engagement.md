# Engagement

Files: `src/shared/Config/Engagement.luau`, `src/shared/Config/Assets.luau`, `src/shared/Logic/Goals.luau`,
`src/shared/Logic/Daily.luau`, `src/shared/Logic/Leaderboard.luau`, `src/server/Services/GoalService.luau`,
`src/server/Services/DailyService.luau`, `src/server/Services/LeaderboardService.luau`, and on the client
`Controllers/EffectsController`, `Controllers/GoalsController`, `Controllers/LeaderboardController`,
`UI/Screens/Goals`, `Views/CashPop`, `Views/ParticleBurst`, `Views/LeaderboardBoard`, `Net/OwnPlot`. Golden items are
in `docs/modules/Factory.md` and parkour times in `docs/modules/Bonus.md`. Specs: `tests/shared/Logic/Goals.spec.luau`,
`Daily.spec.luau`, `Leaderboard.spec.luau`. Decision: ADR 0025.

```luau
Goals.stats(owned, levels, incomeRate, cash, parkourBest)   -- what goals count
Goals.current(goals, done, 3)                                -- the next goals to show
Goals.reached(goals, done, stats)                            -- goals to mark done and pay now
Daily.next(lastDay, streak, Daily.dayOf(os.time()))          -- due?, the streak it pays
Daily.reward(streak, Config.Engagement.daily.rewards, income)
Leaderboard.rank(entries, rows)                              -- income, then climb time, then name
```

## Purchase effects

Client only. When `FactoryState` shows a new machine or a higher level, EffectsController plays the Purchase sound,
throws `effects.particles` sparks at the player's feet and shakes the camera (`Humanoid.CameraOffset`) for
`shakeSeconds`. Once each `popSeconds` it floats the cash that reached the collector since the last pop
(`FactorySim.earnedBetween`, times the boost), gold when that is more than twice the average, meaning a golden item
came in, and plays the Golden sound there. Sounds play through SoundController (`docs/modules/Audio.md`, ADR 0032).

## Goals

`Engagement.goals` is an ordered list. Each goal counts one of: `machines` owned, `levels` bought above level 1,
`income` per second, `cash` held, or `parkour` (1 once the player has climbed it). The HUD shows the first
`shownGoals` not done, with progress bars. GoalService checks every player `goalChecksPerSecond`, marks every reached
goal done in `goals.done` (including ones not shown yet), and pays each one's `reward` (seconds of income, never less
than `minCash`). Rewards are 5 to 20 seconds of income (ADR 0031); at 20 to 90 seconds the 19 goals paid about as
much as the factory over a tier. The balance tool pays them too (`Balance.play` with `Engagement`), once each across
rebirths. Goal IDs are saved: add or reorder goals freely, never rename one.

## Daily streak

UTC days of server time. DailyService waits `daily.delaySeconds` after the save loads, then pays if today was not
paid yet: the next day in a row adds one to the streak, and a gap starts again at 1. `daily.rewards` holds one reward
per day, and a streak longer than the list keeps paying the last. It also pays if a new day starts while the player
is playing. The same for everyone: never random, never paid for.

## Leaderboard

LeaderboardService places a board part (tag `Leaderboard`) at `leaderboard.centre`, beside the parkour tower. Every
`updateSeconds` it sends `LeaderboardState` to everyone: the players ranked by income, then fastest climb, then name,
plus the server's record climb. LeaderboardController draws the table on both faces of the board when it streams in.

## Dev panel

**Reset factory** also forgets the goals done and the streak, so goals start again and day 1 pays again 5 seconds
later. The parkour best is kept.

## Known traps

- The balance tool counts golden items, since they are part of `FactorySim`, but not goals or the daily reward.
- Goal progress on screen uses the last cash the server sent, so a cash goal may show as reached a moment before the
  server pays it.
- Built-in `rbxasset://` sounds can change between Roblox versions; real uploaded sounds replace them in Phase 2.
