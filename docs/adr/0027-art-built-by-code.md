# 0027. Art pass 1: models built by code from config, lighting in the Rojo project

- **Status:** Accepted (Daniel, 2026-12-01, by merging)
- **Date:** 2026-12-01
- **Decided by:** Claude's recommendation, waiting on Daniel

## Context

Playtesters' main complaint was the grey boxes. Phase 2 makes tier 1 look shippable. Daniel does not model, nobody on
the project does, and the agent cannot open Blender or Studio's modelling tools. Free models from the Creator Store
vary in style and quality, often carry scripts, and their licences need checking one by one. The place file is nearly
empty: plots, machines and the parkour course are all built by code from config (ADR 0020, ADR 0021).

## Decision

1. **Models are built by code from parts**, in a consistent low-poly style. `Logic/MachineArt.luau` turns each machine
   into named parts with a shape (block, cylinder, ball), a Roblox material, an optional turn, light and solidity. A
   dropper is a steel hopper on an arm with a glowing band and a lump of ore; a conveyor is a frame, a rubber belt and
   two rails that leave room at the bends; an upgrader is an arch with a glowing curtain; a collector is a brick
   furnace with lava and a chimney. `Logic/Scenery.luau` builds the valley: grass ground over the baseplate, a paved
   plaza, a path with lamps to each plot, trees and rocks from a fixed seed, and (`Logic/Horizon.luau`) green hills and snowy mountains beyond. `Logic/PlotArt.luau` lays each plot's floor: steel tread plates inside a hazard-striped band. All are pure
   Luau, so Lune tests positions, names and materials.
2. **Every look value is in the new `Config/Art.luau`**, the theme file: shared colours, sizes, lights, scenery counts,
   item materials, the UI's colours and fonts, and each machine's colour in `accents` by ID. The check fails when a
   machine has no accent or an accent names no machine.
3. **Items take their dropper's colour** and change material as they pass upgraders: raw ore (slate), then refined
   (metal) after `Art.items.refinedAfter`, then polished (foil) after `polishedAfter`. They are tilted and turn as they
   ride. `FactorySim.itemsAt` now also reports which dropper made each item. Still drawn by the client only.
4. **Lighting lives in `default.project.json`**, like the streaming settings: Future lighting, an afternoon sun,
   atmosphere, bloom, colour correction and sun rays. Rojo applies it on sync. The effect names match the default
   place's (`Atmosphere`, `Bloom`, `SunRays`), so Rojo updates those instead of adding copies.
5. **The UI kit gets the theme's look** in `UI/Kit/Theme.luau` and `Widgets.luau`: rounded panels with a warm gradient
   and a gold rim, outlined chunky text (Fredoka One), amber buttons, cash in green. Every screen picks it up.
6. **Plots get a concrete floor with yellow trim.** A machine's parts remember how see-through and solid they are
   (attributes `ShownTransparency`, `ShownSolid`), so a conveyor or collector hidden behind a better one comes back
   exactly as built.

## Keeping the art swappable

Daniel asked for the art to stay modular, so it can be replaced later. The rule: **visuals never live in gameplay
files, and gameplay never reads visuals.**

- **Data.** The whole theme is `Config/Art.luau`. Buildable files, `Economy`, `Bonus` and the rest hold no colours or
  materials for machines, items, the world or the UI. A new theme is a new copy of this file.
- **Code.** Only three places draw: `Logic/MachineArt` (machines), `Logic/Scenery` (the valley) and the client's
  views (items in `FactoryViewController`, UI through `UI/Kit/Theme`). Services call one function each,
  `MachineArt.pieces` and `Scenery.pieces`, and get back plain parts. Swapping to another style, or to meshes from
  `Config/Assets.luau`, means replacing those modules behind the same functions; no service, handler, save or sim
  changes.
- **Gameplay never depends on looks.** Positions come from `FactoryLayout`, which knows nothing of the art; purchase
  pads, distance checks and income use layout numbers only. Part names inside a machine are not read by any gameplay
  code.
- **Left in gameplay config for now:** the pad, locked-pad, arrow, cash drop and golden-item colours in
  `Factory.colors` and `Bonus`, which are signals to the player rather than theme. Art pass 2 (M2 feature 7) moves them
  if a theme needs to change them.

## Alternatives considered

- **Creator Store models.** Faster for one machine, but mixed styles, scripts to audit, licences to track in
  `docs/ASSETS.md`, and no tests. Kept as an option for set dressing later.
- **Meshes made in Blender.** The best ceiling, but nobody on the project models, and every change would need a person.
- **Lighting set by a script at start.** `Lighting.Technology` cannot be set by game scripts, and Studio would show the
  old look while editing.

## Consequences

- The whole look is data and code: a colour or size change is one config edit, checked by `validate-config`.
- More parts per machine (6 to 20) and about 300 scenery parts. Well inside the draw-call budget, to be measured in
  M2 feature 9 (plan 4.12).
- Code-built models stay simpler than hand-made meshes. If a later pass wants meshes, `MachineArt` is the one place
  to swap: a machine's pieces can become a mesh from `Config/Assets.luau` without touching any service.
- Lighting tuning is in a JSON file the check does not validate; Rojo reports a bad property when it syncs.
