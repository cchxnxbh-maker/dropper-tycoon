# Audio

Files: `src/shared/Config/Assets.luau` (`Sounds`, `Music`), `src/shared/Config/Audio.luau`,
`src/shared/Logic/AudioGate.luau`, `FactorySim.droppedBetween` in `src/shared/Logic/FactorySim.luau`, and on the
client `Controllers/SoundController`. Specs: `tests/shared/Logic/AudioGate.spec.luau`, the `droppedBetween` case in
`FactorySim.spec.luau`, the audio cases in `Config.spec.luau`. Decision: ADR 0032.

```luau
SoundController.play("Purchase")              -- a flat sound
SoundController.play("OreDrop", position)     -- a sound in the world, heard up to its row's range
SoundController.music("Tier1")                -- loops; starting the same track again does nothing
SoundController.setVolume("Music", 0.5)       -- 0 to 1 times the configured group volume; "Master" too
```

## Swapping a sound

1. Find a sound in the Creator Store (create.roblox.com/store/audio). Anything listed there may be used by any
   experience: Roblox's own, the licensed libraries (Pro Sound Effects, Juice Music, Magnetic Records and the like)
   and creators' public uploads. Library and Roblox sounds are the safest, since a creator can take theirs down.
   Daniel's own uploads work too.
2. Put its ID in `Config/Assets.luau` under the key the row uses, with its name in a comment.
3. Tune `volume`, `speed` and the caps in its `Config/Audio.luau` row. `lune run validate-config` checks both files.

## The sounds

| Row | Group | When | Caps |
| --- | --- | --- | --- |
| OreDrop | SFX, in the world | a dropper makes an item (checked 10 times a second) | 0.12 s gap, 4 at once, 70 studs |
| Purchase | SFX | a machine or level bought | 0.1 s, 2 |
| Perk | SFX | a perk bought | 0.1 s, 2 |
| Reward | SFX | daily paid, offline pay, parkour prize, new best climb | 0.3 s, 1 |
| Goal | SFX | a goal done (a short bright ding) | 0.5 s, 1 |
| Rebirth | SFX | the player rebirthed | 1 s, 1 |
| CashPickup | SFX | a cash drop picked up (a simple ka-ching) | 0.5 s, 1 |
| Golden | SFX, in the world | a golden item reached the furnace | 0.5 s, 1, 120 studs |
| Boost | SFX | the clicker boost started | 0.5 s, 1 |
| Climb | SFX | a climb finished that was not a new best | 0.5 s, 1 |
| Click | UI | any button pressed | 0.05 s, 3 |
| Denied | UI | not enough cash for a pad or points for a perk (a gritty buzzer, loud and a little fast) | 0.4 s, 1 |

Music: `Tier1`, a relaxed lofi hip-hop beat, in the Music group (30%), started on join.

On start, SoundController preloads every sound and the track and logs a warning tagged `Sound` with the asset ID of any
that failed to load, so a removed or private sound is easy to find and replace.

## How it works

- **Groups.** A `Master` SoundGroup in SoundService, with `Music`, `SFX` and `UI` under it; volumes multiply.
- **Pools.** Each row gets `playing` Sound instances, made once at init. A world row's sounds sit in pooled
  attachments in `Workspace.Terrain`, moved to the play position each time. Plays rotate through the pool.
- **Caps.** `AudioGate.try(gate, name, caps, now, length)` refuses a start within `gap` seconds of the last one or
  while `playing` copies are still being heard (their length is the sound's `TimeLength`, or one gap before it has
  loaded). A clock that steps back resets the sound rather than silencing it.
- **Ore drops.** `FactorySim.droppedBetween(sim, from, to, out)` lists each dropper that made an item since the last
  check, from the client's factory mirror, so sounds match the items drawn on the belt.
- **Buttons.** SoundController watches PlayerGui for GuiButtons and clicks on `Activated`; `UI/Kit/Widgets` holds no
  sound.
- All sounds are local to the player and never affect cash (ADR 0002).
