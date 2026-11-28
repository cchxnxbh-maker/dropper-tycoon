# 0025. Engagement: golden items, purchase effects, goals, a daily streak, parkour times and a leaderboard

- **Status:** Accepted
- **Date:** 2026-11-28
- **Decided by:** Daniel picked these six of Claude's suggestions to build now; the details are Claude's
  recommendation, accepted by Daniel (2026-11-28)

## Context

After the levels (ADR 0023) and the bonuses (ADR 0024), Daniel asked for more ways to keep players engaged. Claude
suggested eight. Daniel chose to build six now: purchase effects, goals, a daily streak, a leaderboard, a parkour timer,
and golden items. Rebirth and the offline earnings screen stay where the build plan puts them.

## Decision

1. **Golden items.** In every run of `Economy.golden.every` (25) items from one dropper, exactly one is golden and
   worth `multiplier` (10) times as much. A hash of the dropper's ID and the run's number picks which one, so it looks
   random, but `FactorySim` stays pure and exact. The server, the client's mirror and the balance tool all agree, and
   `incomeRate` remains the exact average (+36% here). The balance tool now finishes tier 1 in about 14.5 minutes.
   Golden items are free, so they do not break the rule against random paid rewards.
2. **Purchase effects, client only.** A sound, a burst of sparks at the player's feet and a short camera shake on
   every purchase. Each second a "+$" floats up from the collector with what arrived, gold when a golden item came in.
   Sounds are built-in `rbxasset://` files listed in the new `Config/Assets.luau` until the art pass.
3. **Goals.** An ordered list in `Engagement.goals`, each counting machines owned, levels bought, income, cash held or
   parkour climbs (`Logic/Goals`). The HUD shows the next three. GoalService checks once a second, marks every reached
   goal done (not only those shown) and pays seconds of income with a floor.
4. **Daily streak.** Whole UTC days of server time (`Logic/Daily`). Coming back the next day adds a day; missing a day
   starts again at 1. Day 1 to 7 pay more each day, and day 7 repeats after that. DailyService pays 5 seconds after
   the save loads, and again if a new day starts mid-session. The reward is the same for everyone.
5. **Parkour timer and records.** ParkourService finds each character on the course ten times a second
   (`ParkourLayout.where`). Leaving the first platform starts the timer, and touching the ground stops it. The finish
   counts the time, reward or not. A personal best is saved. The server's fastest climb since it started is announced
   to everyone. A climb under `minSeconds` (15) is not believed. The client now reports every finish, not only when the
   reward is ready.
6. **Leaderboard.** LeaderboardService places a board beside the tower. Every 2 seconds it ranks the server's players by
   income, then fastest climb (`Logic/Leaderboard`), and sends the rows and the record. Each client draws the table on
   both faces.
7. **Save schema version 6** adds `bonus.parkourBest`, `goals.done` and `daily { lastDay, streak }` (migration
   `v006_engagement`, fixture `v006`).
8. **Three new services**, GoalService, DailyService and LeaderboardService. The order becomes: Data, Economy,
   Prestige, Plot, Factory, Purchase, Bonus, Parkour, Goals, Daily, Offline, Leaderboard, Analytics, Monetization, Dev.
   Leaderboard is built before Offline, so it runs right after Daily until Offline arrives.
9. The dev panel's **Reset factory** also forgets goals done and the streak, so the start can be replayed.

## Alternatives considered

- **Truly random golden items.** They would be simpler to describe. But the client could not predict them, and the
  income rate would no longer be exact, which would break the cash counter's prediction.
- **A global leaderboard (OrderedDataStore).** More competitive, but it needs DataStore budget work and moderation of
  names. A server board fits six players per server and can grow later.
- **Client-timed parkour.** It would be smoother, but client time is never trusted (ADR 0002).

## Consequences

- Tier 1 now takes about 14.5 minutes in the balance tool, inside the 12 to 25 minute target. The tool still ignores
  bonuses, goals and the daily reward, so real play runs faster.
- Every number here is a starting value for the balance pass.
- Goal IDs are saved: a goal can be added or reordered, but never renamed.
