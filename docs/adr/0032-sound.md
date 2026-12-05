# 0032. Sound: free Roblox sounds as config rows, one client sound player with rate and concurrency caps

- **Status:** Accepted
- **Date:** 2026-12-05
- **Decided by:** The plan's audio design (plan section 4.6) and Daniel's rule that looks stay swappable (ADR 0027).
  Which sounds, and how loud, are Claude's recommendation, changed and accepted by Daniel after his playtests
  (2026-12-05).

## Context

M2 feature 5 and backlog B-7. Until now the game had two sounds, purchase and reward, both pointing at built-in
`rbxasset://sounds/electronicpingshort.wav` (ADR 0025). The Roblox player installed on Daniel's PC no longer ships
that file (its `content/sounds` holds only eleven character sounds), so purchases were most likely silent.

Since Roblox's 2022 audio privacy change, a sound plays in an experience only when its owner allows it. Sounds
uploaded by Roblox itself, and the professional sound effects library Roblox licensed for every creator (Pro Sound
Effects, APM), are open to every experience. A sound uploaded to some other account is silent here.

## Decision

1. **Sound IDs live only in `Config/Assets.luau`** (`Sounds` and `Music`, by camelCase key), as the code rules
   already say for every asset ID. Every ID is a Creator Store sound: uploaded by Roblox, from a library Roblox
   licensed for all creators (Pro Sound Effects, Juice Music, Magnetic Records), or, for the cash drop's ka-ching, a
   creator's public upload. Each has its name in a comment. Swapping the game's sound is editing that one file.
2. **Each sound is a row in the new `Config/Audio.luau`**, played by a PascalCase name: the asset key, a group (Music,
   SFX or UI, under Master), volume, speed, `jitter` (a random share of speed, so repeats do not drone), `gap` (the
   fewest seconds between two starts), `playing` (the most copies heard at once) and an optional `range` that makes it
   a sound in the world. `validate-config` fails on a row whose asset or group does not exist, a track with no asset,
   an unknown starting track, or an ID that is not `rbxassetid://<number>`.
3. **One client module plays everything: `SoundController`.** It makes the sound groups, a pool of `playing` Sound
   instances per row (world rows get a pooled attachment in `Workspace.Terrain`), and asks the new pure
   `Logic/AudioGate` before each start, so caps are unit tested in Lune. API from the plan: `play(name, position?)`,
   `music(name)`, `setVolume(group, volume)` (for M2 feature 6, settings). Sounds are client only and never touch
   cash or anything saved (ADR 0002).
4. **What plays.** Ore landing near each dropper (OreDrop: found by the new `FactorySim.droppedBetween` 10 times a
   second from the client's factory mirror; quiet, jittered, four at most), a purchase, a perk, rewards (goals, daily
   streak, offline pay, the parkour prize, a new best climb), a goal done (its own short ding), a rebirth, a cash drop picked up, the boost starting, a
   climb finished, a golden item reaching the furnace, every button (watched in PlayerGui, so the UI kit stays free
   of sound) and a sharp buzzer for too little cash or points. Music: one relaxed lofi hip-hop beat for tier 1,
   at 30% volume. Every sound is preloaded on join, and one that fails to load is logged with its asset ID.
5. **EffectsController keeps the visuals** and asks SoundController for the purchase and golden sounds; its own two
   Sound instances are gone.

## Alternatives considered

- **Upload our own sounds.** The best fit for the foundry theme, but it needs Daniel to find and upload files, and
  moderation takes time. The free library is enough to judge the feel; any row can move to an uploaded ID later.
- **Sound IDs inside `Config/Art.luau`.** The code rules already put asset IDs in `Assets.luau`; Art keeps colours,
  materials, fonts and sizes.
- **A sound on every item part** (FactoryViewController). Items are a pooled picture; one place that hears about
  drops and applies the caps is simpler and cannot leak sounds.
- **Per-tier music now.** The cut list drops it first if the phase runs over, and only tier 1 is built; `startMusic`
  and the `music` table are ready for it.

## Consequences

- Every sound choice and volume is a starting value for Daniel's playtest. Changing one is a `data:` commit.
- Sounds are picked from names and descriptions in the Creator Store. Daniel's playtests changed the music twice, the
  refusal buzz, and the goal, cash drop (now a ka-ching) and boost sounds.
- A sound Roblox later removes or makes private goes silent with a warning in the output, and nothing else breaks.
- Settings (M2 feature 6) only has to call `SoundController.setVolume` and save the slider values.
