# 0034. Art pass 2: pads, signs, cash drops, the parkour tower and the leaderboard

- **Status:** Proposed
- **Date:** 2026-12-08
- **Decided by:** Claude's recommendation, waiting for Daniel's playtest

## Context

Art pass 1 (ADR 0026, ADR 0027) gave the machines, the plot floor and the valley the foundry look. The things a player
touches most were left plain: purchase pads were glowing squares with floating text, the plot sign and the leaderboard
were flat slabs, a cash drop was a yellow ball, and the parkour course was grey blocks floating in the air. Some
colours were also still in gameplay config (`Factory.colors`, `Bonus.drops.color`, `Bonus.parkour.colors`,
`Engagement.leaderboard.color`, `Plots.colors`), which ADR 0027 promised this pass would move. Daniel's standing rule:
the art stays swappable, with every look in one theme file and no look in gameplay code.

## Decision

- **Every remaining colour moves to `Config/Art.luau`.** `Art.signals` holds the colours that tell the player something
  (pad, locked pad, arrow, golden item, plain item), `Art.fallbacks` the machine colours used when a machine has no
  accent, `Art.plot` the slab, spawn and sign colours, and new sections `Art.pads`, `Art.sign`, `Art.coin`,
  `Art.tower` and `Art.board` hold the new looks. Gameplay config keeps only sizes and places.
- **Two new pure art modules**, tested by Lune like the others:
  - `Logic/PropArt`: the pad (where `FactoryLayout.pad` puts it, in the theme's colour and material) and its steel
    frame with yellow corner caps, the sign stand (posts on feet, a frame, a yellow cap, a lamp on each post), the same
    stand round the leaderboard, and the cash drop's coin.
  - `Logic/TowerArt`: the parkour tower. Platforms keep their places from `ParkourLayout` and stay the only solid
    climbing parts; they climb through ore colours from coal to diamond, start green and end at a gold finish with a
    glowing rim and a flag. A brick chimney with yellow bands stands in the middle, with a glowing beacon on top that
    shows from every plot. `TowerArt.problems` keeps the chimney at least 3 studs inside the platforms, so it never
    gets in a jump.
- **One part maker.** `Builder.box` moves to `Util/Pieces.make`, so `ParkourService`, `LeaderboardService` and
  `BonusService` build their parts from pieces the same way PlotService does. `ParkourLayout` boxes lose their colour.
- **Decoration never changes play.** Every frame, post, lamp, rim, band and flag is not solid. The pad frame is a child
  of its pad, so the Pads folder still holds only pads. The coin keeps the drop's tag, attributes, size and reach.
- **Client views:** pad signs are small rounded panels whose price turns muted while the player cannot pay it; the
  owner's coin spins and bobs on their client only (standing still with reduced effects on) and shows `$` on both
  faces (`Views/CashCoin`, the symbol in `Strings.Bonus.coinSymbol`); the leaderboard has a gold title, a header band,
  striped rows and ranks in gold, silver and bronze; the plot sign's text is outlined with the number in gold.
- `CLAUDE.md`'s list of the modules that draw gains `Logic/PropArt` and `Logic/TowerArt`.

## Alternatives considered

- **Creator Store models for the props.** Faster to look rich, but mixed styles, scripts to audit and licences to
  track (ADR 0027's reasons still hold).
- **Keeping signal colours in gameplay config.** ADR 0027 left them there as "signals, not theme", but a theme that
  changes the palette needs them too, and two places for colours is what Daniel's rule is meant to stop.
- **Supports from the chimney to each platform.** They read well as a structure, but they would be ledges to stand on
  and would make the climb easier.

## Consequences

- A new theme is still one copy of `Config/Art.luau` plus, for new shapes, new art modules behind the same functions.
- About 140 more parts in the middle of the map (the tower and the board) and 8 per pad. Inside the starting budget;
  M2 feature 9 measures it.
- The chimney sits in the middle of the spiral, so the camera can be blocked for a moment while climbing. If playtests
  find that annoying, `Art.tower.columnRadius` makes it thinner.
