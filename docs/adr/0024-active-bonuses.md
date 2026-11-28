# 0024. Active bonuses: cash drops, a clicker boost and a parkour course

- **Status:** Accepted
- **Date:** 2026-11-28
- **Decided by:** Daniel asked for all three after the first fun gate; the details are Claude's recommendation,
  accepted by Daniel (2026-11-28)

## Context

The first fun gate found that the game gave too few small rewards. Besides machine levels (ADR 0023), Daniel asked
for ways to be active: a clicker that gives a multiplier, cash drops that appear at random, and a parkour course in
the middle of the map that pays 15 minutes of income, for a competitive feel. After his first playtest he found the
course too easy and asked for a harder one that pays less, more often.

## Decision

1. **Cash drops.** One glowing drop at a time appears at a random spot on each player's plot, 15 to 30 seconds after
   the last one was taken or vanished (`Bonus.drops`). Touching it pays 20 seconds of the factory's income, at least
   $10. An untouched drop vanishes after 30 seconds. Spots and delays come from `Rng.stream("CashDrops")`. The server
   holds the drop; the part is a display. `RequestCollectDrop { dropId }` is checked for owner, drop still there and
   distance. The owner's client makes its drop glow through the machines and also asks when the character walks
   within reach, because a drop can land inside a machine where no touch reaches it. Drops are free and not paid for, so they do not break the rule against random paid rewards.
2. **Clicker boost.** A Boost button at the bottom of the HUD. Each click (`RequestBoostClick`, rate limited at 8 a
   second) counts one on a meter; 20 clicks start a boost that doubles factory income for 30 seconds (`Bonus.boost`).
   Clicks during a boost are ignored. EconomyService owns the multiplier, as CLAUDE.md gives it "cash and
   multipliers", and applies it only to cash added as "factory". The client's cash prediction multiplies by it too.
   The boost is not saved.
3. **Parkour course.** Thirty small platforms (4 studs) spiral up around the middle of the ring of plots, about nine
   studs apart edge to edge and 3.5 studs up per step, to a bigger finish platform about 100 studs up (`Bonus.parkour`, `Logic/ParkourLayout`). Reaching it asks for the reward
   (`RequestParkourReward`); the server checks the character is at the finish and the cooldown is over, then pays
   5 minutes of the factory's income (at least $50). Everyone else on the server sees who finished. `validate-config`
   checks every step can be jumped with a default character and the course stays clear of the plots.
4. **Cooldown: once every 5 minutes.** The first build paid 15 minutes once every 15 minutes; Daniel asked for less
   money more often, so it is now 5 minutes of income every 5 minutes. Running it nonstop at most doubles income, so
   the factory stays the main way to earn. Claiming 15 minutes every minute, as first written, would have paid 16
   times the factory and made machines pointless. The claim time is saved, so a rejoin
   does not skip the wait.
5. **Save schema version 5** adds `bonus.parkourClaimedAt` (migration `v005_bonuses`, fixture `v005`).
6. **Two new services**, BonusService (drops, boost meter) and ParkourService (course, reward), start after
   PurchaseService and before the planned Offline service. The full order becomes: Data, Economy, Prestige, Plot,
   Factory, Purchase, Bonus, Parkour, Offline, Leaderboard, Analytics, Monetization, Dev.

## Alternatives considered

- **Instant cash per click.** Simpler, but it rewards auto-clickers directly and competes with the factory. A meter
  that starts a timed multiplier keeps the factory central.
- **Several drops at once.** More to chase, but a cluttered grey-box plot; one at a time is easier to read.
- **Parkour reward with no saved cooldown.** One fewer save field, but leaving and rejoining would reset the wait.

## Consequences

- The balance tool does not count bonuses, so real play is faster than its report. The next fun gate shows by how
  much.
- A character's position is reported by its own client, so an exploiter could teleport to the finish. The cooldown
  limits what that gains; a stronger check is backlog B-5.
