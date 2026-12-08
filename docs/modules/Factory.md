# Factory

Files: `src/shared/Logic/FactorySim.luau`, `src/shared/Logic/KindTypes.luau`, `src/shared/Logic/Kinds/`,
`src/shared/Logic/FactoryLayout.luau`, `src/shared/Logic/Levels.luau`, `src/shared/Config/Factory.luau`, `src/shared/Config/Buildables/`,
`src/server/Services/FactoryService.luau`, `src/client/Controllers/FactoryViewController.luau`,
`src/client/Net/FactoryMirror.luau`, `src/client/Net/PlotMirrors.luau`, `src/client/Net/OwnPlot.luau`,
`src/client/Views/ItemBelt.luau`, `src/shared/Logic/Visiting.luau`. Specs:
`tests/shared/Logic/FactorySim.spec.luau`, `tests/shared/Logic/FactoryLayout.spec.luau`, `tests/shared/Logic/Levels.spec.luau`,
`tests/shared/Logic/Visiting.spec.luau`. Plan sections 4.1, 4.3, 4.4 and 4.12. Decisions: ADR 0002, ADR 0021, ADR 0023,
ADR 0035.

```luau
local defs = Levels.defs(Config.Buildables, ownedIds, levels)   -- owned machines with their levels
local sim = FactorySim.new(defs, { length = FactoryLayout.length(Config.Factory), rate = 10, tick = 0, starts = nil })
FactorySim.step(sim)                 -- one fixed step; returns the cash that arrived
FactorySim.skip(sim, seconds)        -- time past the catch-up cap, paid by the income rate
FactorySim.incomeRate(sim)           -- cash per second
FactorySim.starts(sim)               -- each dropper's start step, for a rebuild or the client
FactorySim.itemsAt(sim, tick, out, maxPerDropper, golden, sources, every)  -- where each item is, for drawing
FactorySim.countAt(sim, tick, maxPerDropper)       -- how many items itemsAt would report, without listing them
FactorySim.earnedBetween(sim, fromTick, toTick)     -- cash arriving in between, without stepping

FactoryService.rebuild(player, ownedIds, levels)   -- after a purchase or on join; tells the client and everyone else
FactoryService.remove(player)                      -- on leave; everyone else stops drawing the plot
FactoryService.getIncomeRate(player)
```

## How it works

One player's factory is one line: a conveyor winding across their plot, droppers above it, upgraders over it and a
collector after its end. Each machine's kind (`Logic/Kinds/<Kind>.luau`) adds it to the line, at its level
(`Logic/Levels`, ADR 0023):

| Kind | Params | What it adds | Each level above 1 |
| --- | --- | --- | --- |
| Conveyor | `speed` (studs a second) | The line runs at the fastest owned conveyor | No levels |
| Collector | `multiplier`, `perLevel` | Items are paid at the collector; the best one counts. No collector, no income | Multiplier + `perLevel` |
| Dropper | `itemValue`, `interval` (seconds), `at` (studs along the belt), `perLevel` | One item every interval | Value + `perLevel` times the base |
| Upgrader | `multiplier`, `at`, `perLevel` | Multiplies items dropped before `at` | Multiplier + `perLevel` |

No items are stored. A dropper drops on steps that are multiples of its interval (from step 0), from the step it
joined a running line; each item arrives `ceil((length - at) / speed * rate)` steps later and is worth `itemValue`
times every upgrader past it times the collector. So the step that pays is a formula, a step allocates nothing, and
the income rate is exact. A rebuild keeps the step count and every running dropper's start, so items on the belt still
arrive.

FactoryService steps every sim through the Scheduler (`FactorySim`, 10 a second) and adds what arrives to cash with
`EconomyService.add(player, amount, "factory")`. Time the Scheduler skipped is paid by the rate.

## Golden items (ADR 0025)

`Economy.golden`: in every run of `every` (25) drops from one dropper, exactly one is golden and worth `multiplier`
(10) times as much. Which one is picked by a hash of the dropper's ID and the run's number (MINSTD, exact in doubles),
so it looks random while `step`, `earnedBetween` and `incomeRate` stay exact and agree on server, client and in the
balance tool. `itemsAt` can also report which items are golden; the client draws them gold, glowing and sparkling.

## Drawing items

The server sends no items. After each rebuild it sends the factory's state to the owner (`FactoryState`) and to every
other player (`PlotFactoryState`, with the plot index). A player who joins is sent every running factory. When a player
leaves, everyone gets `PlotFactoryCleared`. The client builds the same sim from each state (`Net/FactoryMirror` for the
player's own plot, `Net/PlotMirrors` for the others), and every frame asks `itemsAt` for the step that matches
`workspace:GetServerTimeNow()`. Each plot's items are one belt (`Views/ItemBelt`), which moves pooled box parts with
`BulkMoveTo`. The plot's position comes from `PlotLayout.ring` and `Config/Plots.luau`, so it does not need the plot's
parts to be streamed in. `Net/OwnPlot` gives the index and pivot of the player's own plot.

FactoryViewController decides what each belt shows, once per frame:

- **Own plot:** always drawn in full.
- **Another plot:** drawn while the camera is within `Config.Factory.visit.range` (150) studs of its base, measured to
  the nearest point of the base's square (`Logic/Visiting.distance`). From the middle of your own plot, or from the
  leaderboard in the centre, none are drawn.
- **Thinning:** the visited plots together get `visit.itemCap` (300) items. Past that, `Logic/Visiting.stride` picks
  every second item, or every third once the count passes 600 (`visit.maxStride`, 3). `countAt` gives the count
  without listing the items, and `itemsAt` with `every` keeps only items whose drop number is a multiple of it, so the
  same items stay visible as they ride. Above 900 items the cap is exceeded rather than thinning further.

Boxes are anchored and never collide, touch or block. A plot whose owner leaves loses its belt. Decision: ADR 0035.

## The machines (tier 1)

24 machines, each needing the one above it, every number a starting value (`lune run balance` shows the pacing they
give). Levels go up to `Economy.levels.maxLevel` (3), each costing `priceGrowth` (3) times the one before (ADR 0031). A
saved level above the top counts as the top level (`Levels.defs`).

| Machine | Kind | Price | Level 2 | What it does |
| --- | --- | --- | --- | --- |
| StarterConveyor | Conveyor | Free | None | Belt, 8 studs a second |
| BasicCollector | Collector | Free | $44 | Pays items at 1x, +0.48 a level |
| CoalDropper | Dropper | Free | $7 | $1 every 2 s at 405 studs, +240% a level |
| CopperDropper | Dropper | $120 | $240 | $3 every 2.5 s at 390 studs, +240% a level |
| Washer | Upgrader | $580 | $1,200 | 1.5x at 413 studs, +0.48 a level |
| TinDropper | Dropper | $1,100 | $2,200 | $8 every 3 s at 370 studs, +240% a level |
| IronDropper | Dropper | $5,200 | $10,000 | $16 every 3 s at 350 studs, +240% a level |
| FastConveyor | Conveyor | $6,200 | None | Belt, 14 studs a second |
| Sorter | Upgrader | $11,000 | $22,000 | 1.5x at 360 studs, +0.48 a level |
| SilverDropper | Dropper | $12,000 | $32,000 | $35 every 3 s at 320 studs, +240% a level |
| Polisher | Upgrader | $35,000 | $70,000 | 1.5x at 335 studs, +0.48 a level |
| GoldDropper | Dropper | $43,000 | $86,000 | $70 every 3 s at 260 studs, +240% a level |
| Smelter | Upgrader | $56,000 | $110,000 | 1.5x at 240 studs, +0.48 a level |
| BigCollector | Collector | $120,000 | $240,000 | Pays items at 2x, +0.48 a level |
| EmeraldDropper | Dropper | $200,000 | $400,000 | $180 every 3.5 s at 210 studs, +240% a level |
| Painter | Upgrader | $470,000 | $940,000 | 1.5x at 185 studs, +0.48 a level |
| RubyDropper | Dropper | $1,100,000 | $2,200,000 | $380 every 3.5 s at 160 studs, +240% a level |
| Engraver | Upgrader | $2,300,000 | $4,600,000 | 1.5x at 110 studs, +0.48 a level |
| TurboConveyor | Conveyor | $6,900,000 | None | Belt, 22 studs a second |
| SapphireDropper | Dropper | $6,900,000 | $17,000,000 | $850 every 4 s at 90 studs, +240% a level |
| Plater | Upgrader | $13,000,000 | $26,000,000 | 1.6x at 60 studs, +0.48 a level |
| DiamondDropper | Dropper | $26,000,000 | $52,000,000 | $1900 every 4 s at 30 studs, +240% a level |
| Crystallizer | Upgrader | $42,000,000 | $84,000,000 | 1.6x at 45 studs, +0.48 a level |
| MegaCollector | Collector | $200,000,000 | $400,000,000 | Pays items at 3x, +0.48 a level |

A better conveyor or collector replaces the old one on the line, and only the best of each is shown
(`FactoryLayout.rank`, `PlotService/Builder.showBestOfKind`).

## Layout

`Config/Factory.luau` places the line on every plot (in plot studs; negative z is the front, where the spawn is) and
sizes the machines; what they look like is `docs/modules/Art.md`. The line is a `path` of corners joined by runs along x or z: three rows of 120 studs joined by
two bends of 30, 420 studs in all, ending at the front row's left end with the collector. Each dropper and upgrader
has its pad beside it, on the belt's left (`FactoryLayout.padPoint`): the back two rows' pads share the wide gap
between them, and the front row's pads face the spawn. Droppers hang their post on the belt's right, away from the
pad. Conveyors and collectors are not on one spot of the belt, so their pads keep a `pad` position in config, in two
short rows near the spawn. A pad the player cannot afford yet is drawn grey (`Factory.colors.padLocked`), on that
player's screen only. A big green arrow bobs and pulses over the cheapest pad they can pay for now, and that pad
glows through the machines (`Purchase.cheapest`, lowest ID on a tie; `Views/CheapestArrow`, `Factory.colors.arrow`).
With nothing affordable, there is no arrow. `Logic/FactoryLayout` gives points on the
belt and the directions it runs (which `Logic/MachineArt` builds each machine from) and turns a pad into a box, and
`problems` checks the factory
fits: the path runs straight and stays on the plot with its collector, every `at` is on the belt, off the bends and at
least a dropper's width from the next machine, and every pad is on the plot and clear of the spawn, the line and other
pads. `validate-config` runs it.

## Adding a machine

1. Add `src/shared/Config/Buildables/<Id>.luau` (copy one of the same kind), with its pad position and, for levels,
   a `levelPrice`.
2. Add its name to `Strings.Buildables` under its ID with a lowercase first letter, and its colour to `Art.accents`.
3. Run `lune run check`. It regenerates the index and checks params, requirements, the name and the layout.

## Known traps

- Changing a conveyor's speed or a dropper's `at` changes travel times; items already on the belt arrive by the new
  numbers after the next rebuild.
- `interval` is rounded to whole steps, so 0.25 seconds at 10 steps a second becomes 0.3 (shown in the income rate).
