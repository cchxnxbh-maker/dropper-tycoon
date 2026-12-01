# Art

Files: `src/shared/Config/Art.luau`, `src/shared/Logic/MachineArt.luau`, `src/shared/Logic/Scenery.luau`,
`src/server/Services/PlotService/Builder.luau` (`box`, `scenery`, `showBestOfKind`),
`src/client/Controllers/FactoryViewController.luau` (items), `src/client/UI/Kit/Theme.luau` and `Widgets.luau` (UI),
and the `Lighting` node in `default.project.json`. Specs:
`tests/shared/Logic/MachineArt.spec.luau`, `tests/shared/Logic/Scenery.spec.luau`. Decisions: ADR 0026 (theme),
ADR 0027 (how the art is built).

```luau
MachineArt.pieces(def, Config.Factory, Config.Art)   -- the named parts of one machine, in plot studs
Scenery.pieces(Config.Art, Config.Plots)             -- every part of the valley, in world studs
PlotArt.pieces(Config.Art, Config.Plots)             -- every part of one plot's floor, in plot studs
Scenery.problems(Config.Art)                         -- art values that cannot work together (run by validate-config)
Builder.box(piece, pivot, parent)                    -- one part from a piece: shape, material, turn, light, solidity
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

## The plot floor

`PlotArt.pieces` lays a factory floor on each plot's slab: `platesPerSide` squared steel tread plates
(`plateMaterial`, a checker of `plateColors`) with `plateGap` seams where the dark slab (`Plots.colors.base`) shows
through, inside a band `trimWidth` wide of dark metal (`hazardDark`) striped yellow (`colors.trim`) every
`stripeLength`, and a yellow bollard with a dark cap on each corner. `PlotArt.problems` fails the check when the band
leaves no room for plates or the seams are wider than a plate.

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

- `Builder.box` looks materials up by name. A misspelt material errors at runtime in Studio; the MachineArt spec checks
  machine materials, so keep its list in step when adding one.
- A machine's parts may be see-through or not solid by design. `showBestOfKind` restores those from the attributes
  `ShownTransparency` and `ShownSolid`, so do not set `Transparency` on machine parts anywhere else.
- If the place has no baseplate, the grass slab is still the floor; if it has one, the slab hides it.
