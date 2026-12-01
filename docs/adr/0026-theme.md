# 0026. The theme: an ore and gem foundry

- **Status:** Accepted
- **Date:** 2026-12-01
- **Decided by:** Daniel, picking Claude's recommendation (2026-12-01)

## Context

The build plan left the theme and name open until art starts in Phase 2. Phase 1 already named its machines after a
mine and a foundry: Coal to Diamond Droppers, a Washer, Smelter, Polisher and Crystallizer, a furnace-like collector.
Daniel's playtesters said most about the art, so Phase 2 starts with an art pass, and the art needs a theme.

## Decision

An ore and gem foundry. Droppers pour raw ore in their own colour onto rubber belts; upgraders wash, smelt and polish
it under glowing arches; a brick furnace full of lava takes it in. The world is a grassy valley ringed by boulders,
with concrete factory floors and hazard-yellow trim. The UI follows: dark iron panels, gold rims, amber buttons.

The game's name is not part of this record. It is needed before the Live experience's page (Phase 4), not before art.

## Alternatives considered

- **Candy factory.** Bright and popular with younger players, but every machine, item and string would be renamed and
  recoloured, about one extra session with nothing new to play.
- **Sci-fi space factory.** Neon and metal look good with the new lighting, but it means the same renaming, and
  glowing gems already give the foundry its neon.
- **Toy workshop.** Cosy, but small items read poorly on a long belt, and it means the same renaming.

## Consequences

- Nothing already built is renamed; all of the art time goes into how it looks.
- Ore colours give every dropper a clear identity, so a player can tell their machines apart at a glance.
- Changing the theme later means new colours in `Config/Art.luau` and each machine's `accent`, new names in
  `Config/Strings.luau`, and new models in `Logic/MachineArt.luau`; the systems underneath do not change.
