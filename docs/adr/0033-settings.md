# 0033. Settings: four volume sliders, a menu size, reduced effects, saved per player on the server

- **Status:** Accepted
- **Date:** 2026-12-05
- **Decided by:** The plan asks for volume sliders, reduced effects and a UI scale (plan sections 2, 4.5, 4.6 and the
  Phase 2 table). How they are built is Claude's recommendation, accepted by Daniel after his playtest (2026-12-08).

## Context

M2 feature 6. Sound (ADR 0032) made the groups Master, Music, SFX and UI and `SoundController.setVolume` for this
screen. Daniel wants menus and text big. The plan also lists key rebinding, but the game has no keyboard actions of
its own yet (pads are walked onto, buttons are clicked), so there is nothing to rebind.

## Decision

1. **Six settings, saved on the server.** Volumes for Master, Music, Sound effects and Button clicks (whole percents,
   0 to 100, each scaling its group's configured volume), the menu size (a whole percent, 50 to 200 allowed in a save;
   the screen offers 80, 90, 100, 110 and 120) and reduced effects (on or off). Save schema version 10 adds
   `settings`; migration `v010_settings` gives everyone full volume, normal size and all effects. A rebirth keeps them
   (plan section 2). Roblox gives the client no storage of its own, so the server save is the only way they follow
   the player to another device.
2. **One rule for the save and the request.** `Logic/Settings.rule` checks both, so a request the save would refuse is
   dropped (with a strike) before it reaches a handler.
3. **The one request with numbers in it.** `RequestSaveSettings` sends all six values. CLAUDE.md says clients send IDs
   only, never prices, amounts or positions; that rule protects cash, score and the world. Settings are the player's
   own preferences, touch none of those, and every value is bounded by the rule, so this is a deliberate exception.
4. **The client holds the live copy.** `SettingsService` (after Tutorial in the start order; it needs only
   DataService) sends `SettingsState` once on join and saves what the client sends. `SettingsController` applies every
   change at once and sends at most one save every 1.5 seconds, never while a slider is held. The limit (3, then 1 a
   second) leaves room above that.
5. **Menu size by UIScale, per piece.** Every top-level piece of every screen gets a UIScale, so each grows round its
   own anchor and stays where it was put (a UIScale on the whole screen would push the bottom buttons off it). A big
   panel grows only until it covers 96% of the screen (`Logic/Settings.fit`). 120% is the largest step at which
   Rebirth, Boost and Settings still sit side by side.
6. **Reduced effects** turns off the purchase sparks, the camera shake and the floating cash over the collector. Sounds,
   the tutorial line and the cheapest-pad arrow stay, because they carry information.
7. **The screen.** A Settings button at the bottom right, mirroring Rebirth on the left. The panel has a slider per
   volume (drag or click the bar, or press - and +, 5% a step), the menu size with < and >, the reduced effects switch,
   the build version and Close. It is 72% of the screen wide and 92% tall, with even gaps between rows, and draws in
   front of every other screen. Slider colours live in `Art.ui.colors`; text in `Strings.Settings`; steps and timing in
   the new `Config/Settings.luau`.

## Alternatives considered

- **Client-only settings.** Lost on every new device or server, and Roblox has no client storage to keep them in.
- **One request per setting (`{ key, value }`).** Smaller payloads, but one slider drag would send dozens; sending the
  whole set after a pause is fewer requests and one simple rule.
- **A UIScale on each ScreenGui.** It scales positions too, so anything at the bottom or right edge moves off screen.
- **Key rebinding.** Nothing to rebind yet; B-10 in the backlog, for when the game has its own keys.

## Consequences

- Adding a setting is a field in `Logic/Settings` (type, rule, defaults, copy, same), a migration, a fixture and a row
  on the screen.
- Removing or changing a menu size step needs no migration: a saved size that is no longer offered is shown as
  saved and steps from the nearest offered one.
- Every number is a starting value for the playtest.
