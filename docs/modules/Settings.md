# Settings

Files: `src/shared/Logic/Settings.luau` (shape, rule, defaults, slider and size maths), `src/shared/Config/Settings.luau`
(steps and timing), `src/shared/Config/Strings.luau` (`Settings`), `src/shared/Config/Art.luau` (`ui.colors.sliderTrack`,
`sliderFill`), `src/server/Services/SettingsService.luau`, `src/server/Net/Handlers/RequestSaveSettings.luau`,
`src/server/Migrations/v010_settings.luau`, and on the client `Controllers/SettingsController` and
`UI/Screens/Settings`. Specs: `tests/shared/Logic/Settings.spec.luau`, `SaveLoad.spec.luau`, `Config.spec.luau`.
Decision: ADR 0033.

```luau
local volume = Settings.snapVolume(0.73, Config.Settings.volumeStep) -- 75
local size = Settings.stepScale(100, Config.Settings.uiScales, 1) -- 110
if not SettingsController.reducedEffects() then ... end
```

## The settings

| Field | Values | What it does |
| --- | --- | --- |
| `master`, `music`, `sfx`, `ui` | whole percent, 0 to 100 | `SoundController.setVolume(group, value / 100)` for Master, Music, SFX and UI |
| `uiScale` | whole percent; a save holds 50 to 200, the screen offers `Config.Settings.uiScales` (80 to 120) | a UIScale in each top-level piece of every screen |
| `reducedEffects` | true or false | no purchase sparks, camera shake or floating cash (EffectsController) |

New players and migrated saves start at 100, 100, 100, 100, 100, false. A rebirth keeps them.

## How a change travels

1. The player drags a slider or presses a button. `SettingsController` changes its live copy, applies it at once and
   marks it unsaved.
2. Every `Config.Settings.saveSeconds` (1.5 s) it sends the whole set with `RequestSaveSettings`, unless a slider is
   still held or nothing changed.
3. ServerNet checks it against `Logic/Settings.rule` and the limit (3, then 1 a second). `SettingsService.save` writes
   it through `DataService.mutate`; the same settings again write nothing.
4. On the next join `SettingsService` sends `SettingsState` and the controller applies it, unless the player already
   changed something in the first moments, which then wins and is sent.

## The menu size

A UIScale named `SettingsScale` goes into every direct child of every ScreenGui in PlayerGui (except Roblox's own
`TouchGui` and `Freecam`), including screens and pieces made later. Each piece grows round its own AnchorPoint, so the
bottom buttons stay at the bottom. `Settings.fit` caps a big piece so it covers at most `screenRoom` (96%) of the
screen's width or height; sizes under 100% always apply in full.

## Adding a setting

A field in `Logic/Settings` (type, rule, `defaults`, `copy`, `same`), the next migration and fixture, the type in
`ClientStore`, a row in `UI/Screens/Settings` and its text in `Strings.Settings`.
