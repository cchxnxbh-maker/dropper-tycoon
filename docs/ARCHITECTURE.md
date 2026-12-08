# Architecture

How the game is put together, as it is built today. The founding design is sections 3 and 4 of the build plan; this
file follows what the code actually does and says where it differs. Each system has its own page in `docs/modules/`,
and every decision behind it is in `docs/adr/`.

Update this file in the same branch whenever a system, boundary or owner changes (plan section 9).

## The big picture

The game has three layers.

1. **Pure logic** (`src/shared/Logic`). Plain Luau that knows nothing about Roblox: no `game`, no clock, no bare
   `pairs`. It is tested in the terminal with Lune, in seconds, without Studio.
2. **Server services** (`src/server/Services`). They own every piece of state that is saved or scored, and they are
   the only code that changes it.
3. **Client controllers** (`src/client/Controllers`). They display state and send requests. They never decide
   anything.

Between client and server there is exactly one door: the remotes listed in `src/shared/Network/Remotes.luau`.

```
            CLIENT (one per player)                         SERVER (one per game server)
  ┌──────────────────────────────────────┐      ┌───────────────────────────────────────────┐
  │ Main.client.luau                     │      │ Main.server.luau                          │
  │   Controllers: Ping, Sound, Settings,│      │   Services, in start order:               │
  │   PlotSign, Hud, Pad, FactoryView,   │      │   Data → Economy → Plot → Factory →       │
  │   Bonus, Effects, Goals, Tutorial... │      │   Purchase → Bonus → Parkour → Goals →    │
  │   UI: Kit, Screens (Hud, Goals, Dev) │      │   Daily → Offline → Tutorial →            │
  │                                      │      │   Settings → Leaderboard → Dev            │
  │   Views: PlotSign, PurchasePad, ...  │      │   Net: ServerNet → Pipeline → Handlers    │
  │   Net: ClientStore ◀ StateSync       │      │                                           │
  │   Net: ClientNet ────────────────────┼──────┼─▶ (every request checked before a handler)│
  │         ◀────────────────────────────┼──────┼── ServerNet.send (state, answers)         │
  └──────────────────────────────────────┘      │   DataService ─▶ ProfileStore ─▶ stores   │
                    │                           └───────────────────────────────────────────┘
                    │      SHARED (ReplicatedStorage.Shared, both sides read it)  │
                    └──▶  Config · Logic · Network · Types · Util  ◀──────────────┘
```

Planned services (Analytics, Monetization) take their places in the order as they are
built. The full order is in the next section.

## Where code lives (ADR 0004)

| Folder | In Roblox | Holds |
| --- | --- | --- |
| `src/server` | ServerScriptService.Server | Services, Net, Migrations, DevCommands, server-only Config, Vendor, Dev |
| `src/client` | StarterPlayerScripts.Client | Controllers, Net (ClientNet), UI Kit and Screens, Views, Dev |
| `src/shared` | ReplicatedStorage.Shared | Config, Logic, Network, Types, Util. Exploiters can read all of it |
| `src/first` | ReplicatedFirst.First | Loading screen only (empty so far) |
| `Packages/` | ReplicatedStorage.Packages | Wally packages: Signal, Trove (and `t`, unused, to be removed) |
| `place/Game.rbxl` | the place file | Map and models. Plots are built by code until art arrives (ADR 0020) |

Only the two `Main` files are Scripts. Everything else is a ModuleScript with `--!strict` on line one. StarterGui stays
empty: UI is built by code (ADR 0007).

## Start-up

Both entry points stay thin: they apply log settings from config, init every module, then start every module, in
order, then drive the Scheduler from `RunService`.

**Server order (ADR 0020, ADR 0024, ADR 0025, ADR 0030, ADR 0033):** Data, Economy, Prestige, Plot, Factory, Purchase,
Bonus, Parkour, Goals, Daily, Offline, Tutorial, Settings, Leaderboard, Analytics, Monetization, Dev. Built so far: Data,
Economy, Prestige, Plot, Factory, Purchase, Bonus, Parkour, Goals, Daily, Offline, Tutorial, Settings, Leaderboard, Dev. A service may call only services earlier in the order, and there
are no circular requires. Dev is last because dev commands may call anything.

After the services, `ServerNet` starts with the handler table and a session gate (`DataService.isPlaying`), and in
Studio the abuse suite runs against the real remotes.

**Client order:** ClientNet first (controllers talk through it), then StateSync (it fills ClientStore from what the
server sends), then the controllers.

The server seeds `Rng` once per session and logs the seed, so a session can be replayed (ADR 0016).

## Who owns which state

Each piece of state has exactly one owner. Others read it through the owner's public functions or listen to its
signals. Nobody reads another module's tables.

| State | Owner | Read with | Change with | Status |
| --- | --- | --- | --- | --- |
| Saved player data, session state | `DataService` | `get(player)` (frozen snapshot), `getState`, `isPlaying`, `profileLoaded` | `mutate(player, reason, fn)`, all or nothing | Built (ADR 0019) |
| Plots and plot models | `PlotService` | `getPlot(player)`, `getPlotIndex(player)` | Assigned on load, freed on leave | Built (ADR 0020) |
| Dev panel access, `dev` save section | `DevService` | `isAllowed(player)` | `run(player, command)` | Built (ADR 0020) |
| Remote instances, rate buckets, strikes | `ServerNet` | none | none | Built (ADR 0018) |
| Cash, cash earned this cycle and in all, income boost | `EconomyService` | `getCash`, `getEarned`, `getLifetime`, `cashChanged`, `getBoost` | `add`, `trySpend`, `setBoost`, `startCycle` (rebirth) | Built (ADR 0021, ADR 0024, ADR 0028) |
| Cash drops, boost meter | `BonusService` | none | `collectDrop`, `click` | Built (ADR 0024) |
| Parkour course, `bonus` save section, climb timers, server record | `ParkourService` | `getBest`, `getRecord` | `claim` | Built (ADR 0024, ADR 0025) |
| `goals` save section | `GoalService` | none | `reset` (dev) | Built (ADR 0025) |
| `daily` save section | `DailyService` | none | `reset` (dev) | Built (ADR 0025) |
| `offline` save section: when each player was last seen | `OfflineService` | none | `test` (dev) | Built (ADR 0029) |
| `tutorial` save section: whether the tutorial is over | `TutorialService` | none | `skip`, `reset` (dev) | Built (ADR 0030) |
| `settings` save section: volumes, menu size, reduced effects | `SettingsService` | `get(player)` | `save(player, settings)` | Built (ADR 0033) |
| Live settings on the client | `SettingsController` | `get()`, `reducedEffects()` | The settings screen | Built (ADR 0033) |
| The leaderboard board | `LeaderboardService` | none | none | Built (ADR 0025) |
| Running factory simulation | `FactoryService` | `getIncomeRate` | `rebuild` | Built (ADR 0021) |
| Owned buildables and their levels | `PurchaseService` | `owns` | `tryPurchase` | Built (ADR 0021, ADR 0023) |
| `prestige` save section: points, rebirths, perk levels | `PrestigeService` | `effects(player)`, `reborn`, `perksChanged` | `tryRebirth`, `tryBuyPerk`, `reset` (dev) | Built (ADR 0028). Perk-unlocked tiers join with tier 3 |
| Client copy of player data | `ClientStore` | `get(key)`, `changed(key, fn)` | Only `Net/StateSync` | Built, ten entries (ADR 0021, ADR 0024, ADR 0025, ADR 0028, ADR 0030, ADR 0033) |
| Client copy of the factory sim | `Net/FactoryMirror` | `sim()`, `tickAt(serverTime)` | Rebuilt from each `FactoryState` | Built (ADR 0022) |
| Client copies of the visited factories | `Net/PlotMirrors` | `all()`, `tickAt(mirror, serverTime)` | Rebuilt from each `PlotFactoryState`; cleared by `PlotFactoryCleared` | Built (ADR 0035) |

Only `DataService` requires ProfileStore (ADR 0003). Saves store IDs, never prices or rates, so rebalancing never
needs a migration.

## How modules talk

| Situation | Use |
| --- | --- |
| I need a result now | Call a public function of a service earlier in the order |
| Something happened | Fire a signal on the owner. Signals carry facts, never requests |
| Client and server | A remote from `Remotes.luau`, nothing else |
| A part or model and code | A CollectionService tag plus attributes, named once in `Util/WorldKeys.luau` |

Gameplay never stores state in parts. Parts display state.

## Server authority (ADR 0002)

The server decides everything that is saved or scored: cash, purchases, ownership, rebirths, prestige points and time.
Items are numbers on the server; each client draws its own parts, and dropped parts never affect cash. The client may
run the same simulation to predict the cash counter, corrected by the server: a gap under 1% eases over 0.3 seconds, a
larger gap snaps. Client time is never trusted, and logic receives `now` as an argument.

## The network (ADR 0011, ADR 0018)

Every remote is declared once in `Remotes.luau` with a payload rule (built from `Logic/Validate`), a rate limit and a
valid example. `Network/RemoteFolder.luau` is the only code that creates remote instances.

A client request goes through this pipeline in `server/Net/Pipeline.luau` before its handler sees it:

1. Shape limits (`Network/Guard.luau`): string length, table depth and size, no instances or functions.
2. The payload rule.
3. The rate limit (a token bucket, `Logic/RateLimiter.luau`).
4. The session gate: the player's state is `Playing`.

A failure drops the request and counts a strike; 30 strikes in a minute kick the player. Handlers (one file per
request in `server/Net/Handlers/`) then check ownership, distance and price. Clients send IDs only. Remotes are
RemoteEvents, and the server never invokes a client.

`ClientNet` checks its own requests with the same rules and keeps itself to 80% of each limit, so an honest client
never trips the server. The abuse suite in `Network/AbuseCases.luau` is generated from the definitions: it runs in the
unit tests and, in Studio, through the real remotes at the start of every playtest.

## Saves (ADR 0019)

`DataService` loads a player's profile through ProfileStore, migrates a copy from its saved `schemaVersion` to the
current one (`server/Migrations/`, one file per version), checks it against `Logic/SaveSchema.luau`, and only then
marks the player `Playing`. A save from a newer build is refused untouched. A save that fails its check is copied to a
quarantine store, never overwritten, and the player is asked to rejoin. `mutate` keeps a change only if the save stays
valid. Session states are Loading, Playing, Releasing and Ended (`Logic/SessionState.luau`).

Every schema change adds a migration and a fixture in `tests/fixtures/saves/` (plan section 12.1). In Studio the real
store is used only on the Dev place with API access on; otherwise a mock store.

## The factory (ADR 0021, ADR 0023)

Each player's factory is a `Logic/FactorySim`: one line built from the machines they own at their levels
(`Logic/Levels`), each kind adding itself from `Logic/Kinds/`. The line is a winding path of straight runs (420
studs in tier 1). Items are not stored. A dropper drops on steps that are multiples of its interval and each item
arrives a fixed number of steps later, so the step that pays is a formula. FactoryService steps every sim at 10 a
second and adds what arrives through EconomyService. The client is sent the numbers to run the same sim
(`FactoryState`, mirrored by `Net/FactoryMirror`) and draws the ore items itself; no item crosses the network. Every
player is also sent each other factory's state (`PlotFactoryState`, ADR 0035), so items ride nearby plots too. The HUD's
cash counter is predicted from the same mirror between server updates (`FactorySim.earnedBetween`,
`Logic/CashDisplay`): small gaps ease, big ones snap. Machine models and purchase pads are
built by PlotService from `Logic/MachineArt`, `Logic/FactoryLayout`, `Config/Factory.luau` and `Config/Art.luau`. Buying: the client asks when its character
is on a pad; a pad sells its machine, then the machine's next level. PurchaseService checks `Logic/Purchase` (what
the pad sells, requirements, distance, cash), spends, saves, places the machine and rebuilds. Details: `docs/modules/Factory.md`, `docs/modules/Economy.md`.

## Art (ADR 0026, ADR 0027)

The theme is an ore and gem foundry. Every model is built by code from parts: `Logic/MachineArt` for machines (each
in its own colour from `Art.accents`), `Logic/Scenery` for the valley PlotService builds at start, both from
`Config/Art.luau`, the theme file. Looks never live in gameplay files and gameplay never reads them, so the theme can be
swapped.
Lighting is set in the Rojo project. The UI kit carries the theme's colours, rims and fonts. Details:
`docs/modules/Art.md`.

## Bonuses (ADR 0024)

Three ways to be active between purchases. BonusService puts one cash drop at a time on each plot and pays seconds of
income when the owner touches it. The HUD's Boost button sends clicks; a full meter makes EconomyService double factory
income for a while. ParkourService builds a spiral course in the middle of the map and pays 5 minutes of income at the
top, once per cooldown, saved in the `bonus` section. Rules live in `Logic/Bonus` and `Logic/ParkourLayout`, numbers in
`Config/Bonus.luau`. Details: `docs/modules/Bonus.md`.

## Engagement (ADR 0025)

One item in every 25 from each dropper is golden and worth 10 times as much, picked by a hash so `FactorySim` stays
exact. The client plays effects on each purchase and floats the arriving cash over the collector. GoalService pays
goals from an ordered list, and DailyService pays a growing login streak. ParkourService times climbs on the server and
keeps best times and the server record. LeaderboardService ranks the players on a board beside the tower. Rules live in
`Logic/Goals`, `Logic/Daily` and `Logic/Leaderboard`, numbers in `Config/Engagement.luau` and `Config/Assets.luau`.
Details: `docs/modules/Engagement.md`.

## Offline earnings (ADR 0009, ADR 0029)

OfflineService stamps `offline.lastSeen` in the save every 30 seconds and when a session stops. When a save loads it
pays the time away, up to a 2-hour cap at half the income rate (raised by the Longer Offline and Better Offline Rate
perks), worked out by `Logic/Offline` from the saved factory, and the client shows the welcome-back screen. It stamps
before it pays, so an absence is paid once. Details: `docs/modules/Offline.md`.

## The tutorial (ADR 0030)

A new player is guided through five purchases: belt, furnace, Coal Dropper, its level 2, Copper Dropper. The step is
never saved: `Logic/Tutorial` works it out from the machines in the save (the first step not finished), and only
`tutorial.done` is saved, at the end or on Skip. TutorialService sends `TutorialState` when the step changes. The client
draws a cyan line from the character to the step's pad, an arrow over it (the green cheapest-pad arrow hides
meanwhile) and a card with one short line. Steps are data in `Engagement.tutorial`. Details: `docs/modules/Tutorial.md`.

## Settings (ADR 0033)

Four volumes (Master, Music, Sound effects, Button clicks), the menu size and reduced effects, saved in the `settings`
save section. SettingsService sends them once on join (`SettingsState`); after that `SettingsController` holds the live
copy, applies each change at once and sends the whole set back (`RequestSaveSettings`, the one request carrying
numbers, bounded by `Logic/Settings.rule`) at most every 1.5 seconds. The menu size puts a UIScale in each top-level
piece of every screen. Details: `docs/modules/Settings.md`.

## Timing (plan section 4.1)

There is no global update loop. Each system registers with `Util/Scheduler.luau`: fixed steps at their own rate
(the factory runs at 10 per second) and render callbacks on the client. `Util/FixedStep.luau` runs at most 5 steps in
one frame; time beyond that is paid by formula, so a stall never costs cash and never spirals. Results are the same at
30, 60 and 144 frames per second.

## Configuration (ADR 0017)

Every tunable number lives in `src/shared/Config`, typed by `Types/Config.luau`. `Config/init.luau` loads the files
listed in `Sources.luau`, checks them against `Schema.luau` and deep-freezes them; a bad value stops start-up with a
readable line. Registries (such as `Buildables/`) are folders with a generated `init.luau` index. Server-only values
(the dev allow-list) live in `src/server/Config`.

Logic and services keep numbers out of code: `check-literals` fails on any number other than 0, 1, 2 or -1 without a
`-- const:` reason. Player-facing text goes through `Config/Strings.luau`, asset IDs through `Config/Assets.luau`.
How each sound plays (group, volume, caps) is a row in `Config/Audio.luau`; only `SoundController` plays sounds
(ADR 0032, `docs/modules/Audio.md`).

## The world (ADR 0020)

Six plots of 160 studs sit in a ring 250 studs from the origin, built by `PlotService` from `Config/Plots.luau`. A
player gets the lowest free plot once their save loads, and spawns there. Streaming is on (settings in
`default.project.json`): each plot streams as a whole, and a player's own plot stays loaded. Client code binds to
tagged models when they stream in and never assumes an instance exists.

## The check (ADR 0015)

`lune run check` runs, in order and stopping at the first failure: index regeneration, StyLua, Selene, Rojo sourcemap
plus luau-lsp analyze, `check-literals`, `validate-config`, `balance` (a fresh factory played from config against the
pacing targets, ADR 0022, then ten rebirth cycles in a row against the rebirth targets, ADR 0028), then the unit tests. The pre-commit hook and GitHub Actions
run the same command. Details: `docs/modules/check.md`.

## Differences from the plan

| Plan says | Code does | Why |
| --- | --- | --- |
| `t` for payload rules | `Logic/Validate` | One rule system for config, saves and payloads (ADR 0018) |
| `Util/Signal`, `Util/Trove` | Wally packages `Signal`, `Trove` | Maintained packages (ADR 0005) |
| Plot template in the place file | Plots built by code from config | No art yet; the place file stays nearly empty (ADR 0020) |
| Rate limiter in `server/Net` | `shared/Logic/RateLimiter` | So the client can respect the same limits (ADR 0018) |
| Start order without Dev | Dev added last | Dev commands may call any service (ADR 0020) |
| Buildables name a model in ServerStorage | Buildables give a pad position; models built by code from parts, coloured by the theme file | Nobody on the project models; the look stays data (ADR 0021, ADR 0027) |
| A map built in the place file | The valley built by code from `Config/Art.luau` | Same reason; one seed gives the same valley everywhere (ADR 0027) |
| Items move along conveyor paths | Item positions come from a formula, no item list | No allocation per step, exact income rate (ADR 0021) |
| ClientStore with path patches | Nine entries, one per state message | Enough so far (backlog B-3) |
| Rebirth unlocks at about 45 minutes; 8 perks | Unlocks at about 15 to 20 minutes; 5 perks now, offline and tier 3 perks join with their systems | Daniel asked for rebirth sooner (ADR 0028) |
| Perk multipliers in a pipeline in EconomyService | Income and dropper speed enter the factory sim; the clicker boost stays in EconomyService | The client's mirror and the balance tool then pay exactly what the server pays (ADR 0028) |
| Twelve tier 1 machines, a straight belt | 24 machines with levels on a 420-stud winding belt | The first fun gate found the waits too long (ADR 0023) |
