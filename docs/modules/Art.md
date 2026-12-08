# Art

Files: `src/shared/Config/Art.luau`, `src/shared/Logic/MachineArt.luau`, `src/shared/Logic/Scenery.luau`,
`src/shared/Logic/PropArt.luau` and `src/shared/Logic/TowerArt.luau` (ADR 0034), `src/shared/Util/Pieces.luau` (pieces
into parts), `src/server/Services/PlotService/Builder.luau` (`box`, `scenery`, `showBestOfKind`),
`src/client/Controllers/FactoryViewController.luau` (items), `src/client/UI/Kit/Theme.luau` and `Widgets.luau` (UI),
and the `Lighting` node in `default.project.json`. Specs:
`tests/shared/Logic/MachineArt.spec.luau`, `tests/shared/Logic/Scenery.spec.luau`, `PropArt.spec.luau`,
`TowerArt.spec.luau`. Decisions: ADR 0026 (theme), ADR 0027 (how the art is built), ADR 0034 (art pass 2).

```luau
MachineArt.pieces(def, Config.Factory, Config.Art)   -- the named parts of one machine, in plot studs
Scenery.pieces(Config.Art, Config.Plots)             -- every part of the valley, in world studs
PlotArt.pieces(Config.Art, Config.Plots)             -- every part of one plot's floor, in plot studs
PropArt.pad(def, Config.Factory, Config.Art)         -- a purchase pad; PropArt.padFrame gives its frame, in pad studs
PropArt.signStand(Config.Art, Config.Plots)          -- the posts, frame, cap and lamps round a plot's sign
PropArt.boardStand(Config.Art, leaderboard, 1)       -- the same stand round the leaderboard, in world studs
PropArt.coin(Config.Art, Config.Bonus.drops)         -- a cash drop's coin
TowerArt.pieces(Config.Bonus.parkour, Config.Art)    -- the parkour tower: platforms, chimney, finish dressing
Scenery.problems(Config.Art)                         -- art values that cannot work together (run by validate-config,
                                                     -- with PlotArt, PropArt and TowerArt.problems)
Pieces.make(piece, pivot, parent)                    -- one part from a piece: shape, material, turn, light, solidity
```

## The look

An ore and gem foundry. `Config/Art.luau` is the theme: no gameplay file holds a look, and no gameplay code reads one
(ADR 0027, "Keeping the art swappable"). Each machine has a colour in `Art.accents` by ID: a dropper's ore, an
upgrader's glow, a conveyor's rails, a collector's lava; the check fails if one is missing. Shared colours (steel, frame, belt, brick, trim, the valley's greens and greys)
and every size are in `Config/Art.luau`.

| Kind | Model |
| --- | --- |
| Dropper | Steel post and arm on the belt's right, a diamond-plate hopper with a glowing band, a nozzle, a glass lump of ore on top |
| Conveyor | Dark metal frame, rubber belt, two rails in the accent colour. At a bend the inside rail stops at the other run's edge and the outside rail runs round the corner |
| Upgrader | Two steel posts on feet, a bar in the accent colour, a see-through glowing curtain with a light, which items pass through |
| Collector | Brick furnace, glowing lava with a light, a steel rim one stud above the belt, a brick chimney at the far corner |

Items are tilted cubes in their dropper's colour that turn as they ride (`Art.items.spinPerStud`). They use the first
of `Art.items.materials` (slate, raw ore) until they have passed `refinedAfter` upgraders, then the second (metal),
then the third (foil) after `polishedAfter`. Golden items
stay gold neon with sparkles.

## Signals

`Art.signals` holds the colours that tell the player something, drawn by their client: `pad` and `padLocked`,
`arrow` (the cheapest pad), `golden` (a golden item) and `item` (an item whose dropper has no accent).
`Art.fallbacks` colours a machine with no accent. Gameplay config holds no colour at all (ADR 0034).

## The plot floor

`PlotArt.pieces` lays a factory floor on each plot's slab: `platesPerSide` squared steel tread plates
(`plateMaterial`, a checker of `plateColors`) with `plateGap` seams where the dark slab (`Plots.colors.base`) shows
through, inside a band `trimWidth` wide of dark metal (`hazardDark`) striped yellow (`colors.trim`) every
`stripeLength`, and a yellow bollard with a dark cap on each corner. `PlotArt.problems` fails the check when the band
leaves no room for plates or the seams are wider than a plate.

## Props (ADR 0034)

`Logic/PropArt` draws the small things a player touches. None of it moves anything gameplay places, and every frame,
post and lamp is not solid.

| Thing | Look |
| --- | --- |
| Purchase pad | Where `FactoryLayout.pad` puts it, in `Art.signals.pad` and `Art.pads.material`; a dark steel frame `frameWidth` wide with a yellow cap on each corner, as children of the pad. The client greys it out (`signals.padLocked`, `pads.lockedMaterial`) while the player cannot pay |
| Pad sign | A rounded gold-rimmed panel `labelWidth` by `labelHeight` studs, `labelLift` above the pad, hidden past `labelDistance` (`Views/PurchasePad`). The price is green while affordable, muted while not |
| Plot sign | The sign face (`Art.plot.sign`) in a frame, a yellow cap on top, a steel post on a foot each side and a lamp on each post (`Art.sign`). The feet stay on the plot. Text outlined, plot number in gold (`Views/PlotSign`) |
| Leaderboard | The same stand (`Art.board`). Gold title, dark header band, striped rows, ranks 1 to 3 in `rankColors` (`Views/LeaderboardBoard`) |
| Cash drop | A gold coin on its edge (`Art.coin`, width `Bonus.drops.size`) with a light. The owner's client puts `Strings.Bonus.coinSymbol` on both faces and spins and bobs it (`Views/CashCoin`); with reduced effects on it stands still |

## The parkour tower (ADR 0034)

`Logic/TowerArt` dresses the course `Logic/ParkourLayout` lays out; it never moves a platform. Platforms are
`tower.platformMaterial` in `platformColors` by height (coal at the bottom to diamond at the top), the first `start`
green and the finish `finish` gold in `finishMaterial`, each with a dark edge under it. The finish has a glowing rim
and a flag on its outer corner. A brick chimney `columnRadius` wide stands in the middle from the ground to
`columnOverhang` above the finish, on a dark plinth, with a yellow band every `bandEvery` studs and a glowing beacon on
top. Only the platforms and the chimney are solid. `TowerArt.problems` keeps the chimney 3 studs inside the platforms.

## The valley

`Scenery.pieces` builds, in `Workspace.Scenery` at server start: a grass slab `groundSize` across whose top is
`groundLift` above the baseplate's (so they never flicker), a cobblestone plaza, a pebble path from the plaza to each
plot's front edge with lamps alternating sides, trees (a trunk and two crowns) and rocks scattered between
`innerRadius` and `outerRadius`. Scattered things keep `clearance` from the plaza, the paths and every plot, and are
placed from `scenery.seed` through `Rng.new`, so every server and test gets the same valley. A thing that finds no clear
spot in 30 tries is left out.

## The grass and the meadow

The grass is Roblox terrain (`Scenery.terrain`): one slab of Grass `terrainDepth` thick whose top stands `terrainLift`
above the plain Ground part, coloured `colors.ground`, then cleared to Air under every plot, path and the plaza with
`terrainMargin` to spare, so no blade pokes through them. The blades come from the place's `Terrain.Decoration`, which
must stay on. A Grass part tiles into a visible checker from afar; terrain does not. The Ground part stays underneath
for wherever terrain has not streamed in.

`Logic/Meadow.luau` (appended to the scenery) dots the grass with `flowerClusters` clusters of `flowersPerCluster`
flowers on stems, in one of `flowerColors`, between `spread.min` and `.max` from the middle, only where Scenery's
clearance check allows. None of it is solid.

## The horizon

`Logic/Horizon.luau` (appended to the scenery) builds what lies beyond the valley from `Art.horizon` and its own seed:
`hills` grassy domes (balls mostly buried, `hillSink`) between `hillRadius.min` and `.max`, which must start beyond
`scenery.outerRadius`, and `mountains` rounded mountains between `mountainRadius.min` and `.max`. A mountain is a half-buried ellipsoid
(Builder stretches a sphere mesh to the box), with a snow cap over its top `snowShare` and a lower shoulder beside it.
The Scenery model streams as `Persistent`, so the mountains show from every plot even past the streaming radius.
Clouds come from Roblox's own `Clouds` under `Workspace.Terrain`, set from `Art.sky` (no images needed).

## Lighting

Set in `default.project.json` under `Lighting`: Future technology, afternoon sun, full environment light (so metal
reflects), and four effects named like the default place's own (`Atmosphere`, `Bloom`, `ColorCorrection`,
`SunRays`), so Rojo updates them instead of adding copies. Neon parts glow through the bloom.

## UI

`Art.ui` holds the colours, fonts and sizes; `UI/Kit/Theme` turns them into Roblox values. Panels are rounded, shaded
from `panelTop` to `panel` with a gold rim; text is outlined in `textStroke`; buttons are amber with a gradient;
headings use Fredoka One. Cash is green. Every screen gets this through `Widgets`.

## Swapping the theme

1. Copy `Config/Art.luau` and change the values: colours, accents, materials, UI, scenery.
2. For a different style of model, replace the kind functions in `Logic/MachineArt` (or the whole of `Logic/Scenery`)
   and keep `pieces` returning parts. Nothing outside those modules needs to change.
3. Rename machines in `Config/Strings.luau` if the theme needs new names. IDs stay, so saves keep working.

## Adding or changing a look

- A colour or size: edit `Config/Art.luau`, then `lune run check`.
- A new machine: its buildable file, its name in `Strings`, and its colour in `Art.accents`.
- A new kind's model: add a function in `MachineArt` and a case in `pieces`; give its parts unique names, and use only
  shapes and materials the spec lists (it checks every real machine).

## Known traps

- `Pieces.make` (behind `Builder.box`) looks materials up by name. A misspelt material errors at runtime in Studio; the MachineArt spec checks
  machine materials, so keep its list in step when adding one.
- A machine's parts may be see-through or not solid by design. `showBestOfKind` restores those from the attributes
  `ShownTransparency` and `ShownSolid`, so do not set `Transparency` on machine parts anywhere else.
- If the place has no baseplate, the grass slab is still the floor; if it has one, the slab hides it.
