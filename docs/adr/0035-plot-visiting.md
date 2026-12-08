# 0035. Plot visiting: items ride nearby plots, thinned past a cap, sent as factory state to everyone

- **Status:** Proposed
- **Date:** 2026-12-08
- **Decided by:** Plan section 4.12; details are Claude's recommendation, awaiting Daniel's playtest

## Context

M2 feature 8, backlog item B-2. Plan section 4.12 says items on other players' plots are not drawn beyond 150 studs,
and when the item cap is reached every second or third item is drawn. Plan section 1 calls visiting the light social
part of the game: you walk over and see what others have built. The plan's budgets are "Item visuals on screen: 600"
and "Data received per client 10 KB/s". Until now a client was sent only its own factory state (ADR 0021) and drew
only its own plot.

## Decision

1. **Every factory state goes to everyone, and no items are sent.** The server sends the same numbers as ADR 0021,
   each factory's state, but now to every other player. `PlotFactoryState` goes out after every rebuild of a factory
   (a purchase, a level, a perk or a rebirth), and a player who joins is sent every factory already running.
   `PlotFactoryCleared` tells everyone when a player leaves their plot. One message is about 1 to 2 KB, so a full
   server of six costs well under the 10 KB/s budget even when a factory is rebuilt often.
2. **The plot index travels in the message.** The client works out where a plot stands from `PlotLayout.ring` and
   `Config/Plots.luau`. It does not need the plot's parts to be streamed in, so a visited belt can be drawn at once
   and does not wait on streaming.
3. **Range is measured to the base's edge.** The distance is from the camera to the nearest point of the plot's base
   square, not its centre. Within `Config.Factory.visit.range` (150 studs) the plot is drawn. With the ring at 250
   studs and 160-stud bases, a player standing in the middle of their own plot does not see neighbours' items, but
   walking to the edge of their plot or onto another plot does. From the leaderboard in the centre, about 170 studs
   from every base, none are drawn. This keeps the item count low, and it is the visiting the plan means: you go to
   look at someone else's belt.
4. **Thinning past a cap.** The own plot is always drawn in full. All visited plots together get a cap of 300 items
   (`Config.Factory.visit.itemCap`), half of the 600 budget; the other half is kept for the player's own plot. Above
   the cap, every second item is drawn, or every third once the count passes 600 (`Visiting.stride`, at most
   `maxStride` 3). Items are picked by their drop number, so the same items stay visible as they ride and nothing
   flickers. Above 900 items the stride stays at 3 and the count goes over the cap, because thinning further would
   leave the belts looking empty. The measured budgets task (M2 feature 9) checks this.
5. **Counting without listing.** `FactorySim.countAt` tells the client how many items the visited plots would show
   before thinning, so it can pick the stride without first listing every item. `FactorySim.itemsAt` takes an `every`
   argument that keeps only the items whose drop number is a multiple of it. Both are visual only.

## Alternatives considered

- **Sending item positions.** Costs bandwidth on every tick. The items are already worked out from the same numbers
  on each client, so this gains nothing, and server authority is unchanged either way.
- **Per-item distance checks.** More work every frame for little gain over one check per plot.
- **Using streamed plot models to find positions.** Models stream in and out, so a visited plot could lose its
  position when it leaves the stream. The ring formula does not depend on streaming.

## Consequences

- `FactoryService` now requires `PlotService`. That service starts earlier in the start order, so no
  change to the order is needed.
- The save schema does not change, so there is no migration.
- New code: `Logic/Visiting` (distance and stride), `Net/PlotMirrors` (the visited factories), `Net/OwnPlot` (now also
  player's own plot index and pivot), `Views/ItemBelt` (one belt, with pooled parts drawn on demand), and the rewritten
  `FactoryViewController`.
- `FactorySim.luau` is now over 300 lines (414). It is not split in this change so the change stays small. Split it
  when it grows again.
- Every number (range, cap, maximum stride) is a starting value for Daniel's playtest.
