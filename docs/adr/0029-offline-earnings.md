# 0029. Offline earnings: paid on join, a welcome-back screen, two offline perks

- **Status:** Accepted
- **Date:** 2026-12-01
- **Decided by:** Daniel set the rule (ADR 0009: capped at 2 hours at half rate, paid once, raised by perks) and the
  two perks' values (ADR 0010). How it is built is Claude's recommendation, accepted by Daniel after his playtest (2026-12-02).

## Context

M2 feature 3. A returning player should see what their factory made while they were away. ADR 0009 fixed the rule,
ADR 0010 the Longer Offline and Better Offline Rate perks, which ADR 0028 held back until this step (B-8). Items are
numbers (ADR 0002), so the pay is a formula. The save had no record of when a player left: `meta.lastJoin` is when the
last session started, which includes the time spent playing.

## Decision

1. **The rule.** Pay = income rate x away time, up to `Economy.offline.capHours` (2), x `Economy.offline.rate` (0.5).
   Absences under `minSeconds` (60) pay nothing and show nothing, so a quick rejoin is quiet. Pay is whole cash.
2. **The income rate** is worked out from the saved factory (owned machines, levels) with the player's perk income and
   dropper speed, by building the same `FactorySim` FactoryService runs (`Logic/Offline.incomeRate`). Golden items
   count as their average. The clicker boost and bonuses do not count.
3. **When it is paid.** The moment the save loads, before the player can do anything. So there is never an unclaimed
   amount, and "unclaimed offline earnings are paid first" on rebirth (ADR 0010) holds by itself. The screen only
   tells the player; its button ("Back to work!") closes it. A Collect button that pays would need a new request, an
   unpaid amount held in memory, and paying it on leave and before a rebirth.
4. **Paid once.** The save gets `offline.lastSeen` (server Unix seconds), stamped every `stampSeconds` (30) while the
   player plays and when the session stops. On join the service computes the payout, saves `lastSeen = now`, then adds
   the cash, all in one frame without yielding. A player is stamped only once their return is settled, so a failed
   settle keeps the old time and is tried again. ProfileStore's session lock keeps two servers from paying the same
   absence. A server crash loses at most 30 seconds of stamps, which pays at most that much extra at half rate.
5. **Save schema version 8** adds `offline = { lastSeen }`. Migration `v008_offline` sets it to 0, which pays nothing:
   the first return after the update shows no screen, the second does.
6. **The perks** use multipliers on the base, like the other perks: Longer Offline (`offlineCap`) x2, x3, x4 for 4, 6
   and 8 hours, costs 10, 40, 120; Better Offline Rate (`offlineRate`) x1.3, x1.6 for 65% and 80%, costs 20, 80, needs
   Longer Offline 1. The shop shows the hours and the percentage the player gets (`Perks.shown` with the base). The
   share never goes above 100%.
7. **The screen.** A big panel in the middle, drawn above the other screens: "Welcome back!", the cash in large green
   text, how long the player was away, and the cap and rate after perks, so the perks make sense. A new theme value,
   `Art.ui.textSizeBig` (72), lets headline text grow past the normal 32-pixel limit. It pops in with a short grow and
   plays the reward sound.
8. **New service** `OfflineService`, between Daily and Leaderboard in the start order. New remote `OfflinePaid`
   (server to client only). Dev panel button **Test away pay** pays as if away `devAwaySeconds` (3 hours) without
   touching `lastSeen`, in Studio and on Dev only.

## Alternatives considered

- **Save the income rate when the player leaves.** Saves store IDs, never rates (plan section 4.7), and a rebalance
  would pay old rates.
- **Use `meta.lastJoin`.** It counts the time spent playing as time away.
- **A Collect button that pays.** See 3. It can be added later if a doubling offer (Phase 5) needs a choice.
- **Absolute perk values (4, 6, 8 hours).** Every other perk multiplies; keeping the base in `Economy.offline` means a
  rebalance of the base moves the perks with it.

## Consequences

- Every number is a starting value for the balance pass. Changing one is a `data:` commit.
- The balance tool's rebirth cycles may now buy an offline perk with points; it does not simulate time away.
- A player who leaves within the first seconds of a session, before their return is settled, keeps their old
  `lastSeen` and is paid for the whole absence on their next return.
