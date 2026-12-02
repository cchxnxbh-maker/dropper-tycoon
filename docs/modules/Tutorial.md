# Tutorial

Files: `src/shared/Config/Engagement.luau` (`tutorial`), `src/shared/Config/Art.luau` (`guide`),
`src/shared/Config/Strings.luau` (`Tutorial`), `src/shared/Logic/Tutorial.luau`,
`src/server/Services/TutorialService.luau`, `src/server/Net/Handlers/RequestSkipTutorial.luau`,
`src/server/DevCommands/ReplayTutorial.luau`, and on the client `Controllers/TutorialController`,
`UI/Screens/Tutorial`, `Views/GuideBeam`. Spec: `tests/shared/Logic/Tutorial.spec.luau`. Decision: ADR 0030.

```luau
local steps = Config.Engagement.tutorial.steps
local index = Tutorial.current(steps, save.factory.owned, save.factory.levels) -- #steps + 1 when all are finished
local text = Config.Strings.Tutorial[Tutorial.textKey(steps[index].id)]
```

## The steps

| # | ID | Finished when | The guide points at |
| --- | --- | --- | --- |
| 1 | Belt | Starter Conveyor owned (free) | its pad |
| 2 | Furnace | Basic Collector owned (free) | its pad |
| 3 | Dropper | Coal Dropper owned (free) | its pad |
| 4 | Upgrade | Coal Dropper at level 2 ($7, paid by the Three Machines goal) | the Coal Dropper's pad |
| 5 | NextDropper | Copper Dropper owned ($27) | its pad |

The current step is the first one not finished, so nothing about the step is saved. A step's text is
`Strings.Tutorial[<id with a small first letter>]`; `validate-config` fails if a step names an unknown machine, a level
step has no level, a step has no text, or a step's pad could not show yet because no earlier step buys what it needs.

## Server

`TutorialService` (after Offline in the start order) checks every playing player `checksPerSecond` (4) times a second.
When the step changes it sends `TutorialState { step, done = false }`; when all are finished it saves
`tutorial.done = true` and sends `done = true`. On join it sends the state at once. `skip(player)` (from the
`RequestSkipTutorial` handler) and `reset(player)` (dev) set the flag. It logs "tutorial over" with `how` finished or
skipped.

## Client

`TutorialController` follows `ClientStore.tutorial`. While not done: the card (bottom middle, above Boost) shows
"Step i of 5" and the step's line in big text with a Skip button; a cyan line (`Views/GuideBeam`) runs from the
character to the step's pad and a cyan arrow (`Views/CheapestArrow` in the guide colour) bobs over it. PadController
hides its green cheapest-pad arrow meanwhile. The guide is re-pointed 4 times a second, so it finds a pad that streams
in late and follows a respawned character. When the last step is finished the card shows `Strings.Tutorial.finished`
in green for `finishSeconds` (5); a skip or a returning player sees nothing.

## Save

`tutorial = { done }`, schema version 9. `v009_tutorial` sets `done` true when the save owns any machine or has a
rebirth. A rebirth keeps it.

## Testing in Studio

- Dev panel **Replay tutorial** empties the factory, cash, goals and streak and starts the tutorial again. Studio and
  the Dev place only.
- With the mock store (a Studio playtest without API access) every player is new, so the tutorial runs on every play.
  With real saves, a save that already owns machines was marked done by the migration; use Replay tutorial.
