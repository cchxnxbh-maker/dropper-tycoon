# 0030. The new-player tutorial: five steps worked out from the factory, a guide line, a skip button

- **Status:** Accepted
- **Date:** 2026-12-02
- **Decided by:** The plan asks for "a short tutorial" that gets a new player to a first dropper and cash within 60
  seconds (plan section 1), "guided without words where possible" (M2 feature 4). How it is built is Claude's
  recommendation, accepted by Daniel (2026-12-02).

## Context

M2 feature 4. A new player spawns on an empty plot with three free pads in a row (belt, furnace, Coal Dropper), and
the green cheapest-pad arrow already points at the next one. Nothing tells them what pads are, that ore becomes cash,
that a bought machine's pad sells upgrades, or that saving up is the loop. ADR 0010 already lists "the tutorial flag"
among what a rebirth keeps.

## Decision

1. **Five steps, each finished by a purchase.** Build the belt, build the furnace, build the Coal Dropper, upgrade it
   to level 2, buy the Copper Dropper. Steps live in `Engagement.tutorial.steps` as data (`kind` "owns" or "level", the
   machine, the level), checked by `validate-config` (`Tutorial.problems`), which also fails when a step's pad could not show yet because no earlier step buys what it needs. The first three pads are free, so a first
   dropper takes seconds; the goal rewards for three machines and a first level pay for steps 4 and 5, so the whole
   tutorial takes about a minute and teaches the loop: buy, earn, upgrade, save up.
2. **The step is worked out, not saved.** The current step is the first one whose machine or level the save does not
   have (`Logic/Tutorial.current`). So a player who leaves halfway comes back on the right step, and one who jumps
   ahead is never asked to go back. Only `tutorial.done` is saved: true once every step is finished or the player
   skips.
3. **Server owned, like everything saved.** `TutorialService` checks each player 4 times a second (as GoalService
   does), sends `TutorialState { step, done }` when the step changes, and sets `done` at the end. It pays nothing and
   changes nothing else, so it cannot be abused; skipping costs nothing either. It needs only DataService, and sits
   after Offline in the start order.
4. **Without words where possible.** A cyan line runs from the character to the step's pad and a cyan arrow bobs over
   it, with a glow on the pad. The green cheapest-pad arrow hides while the tutorial runs, so only one arrow shows
   the way. A card at the bottom, above Boost, gives one short line per step in big letters ("Walk onto the glowing
   pad to build a belt"), a small "Step 2 of 5", and a Skip button. After the last step it says "You're a foundry
   boss! Keep building" in green for 5 seconds. Colours and widths live in `Art.guide`, text in `Strings.Tutorial`.
5. **Skip** sends `RequestSkipTutorial` (no payload, 2 then one every 2 seconds), which sets `done`.
6. **Save schema version 9** adds `tutorial = { done }`. Migration `v009_tutorial` sets it true for a player who owns
   any machine or has rebirthed, so existing players never see it, and false for an empty factory. A rebirth keeps
   it (ADR 0010).
7. **Dev panel: Replay tutorial** empties the factory, cash, goals and streak and sets `done` false, in Studio and on
   Dev only.

## Alternatives considered

- **Save the step number.** It can disagree with the factory (a player who bought ahead, or a rebirth) and needs a
  rule to fix it; working it out from the save cannot be wrong.
- **Client-only tutorial.** Simpler, but a new device or a cleared client would show it again, and the server could
  not log how many finish (plan section 12.3 watches tutorial completion).
- **A cash reward for finishing.** The goals already pay along the way; a bigger reward would shift the balance
  targets for nothing a new player notices.
- **Text-heavy panels or a camera tour.** M2 asks for few words; most new players skip long text.

## Consequences

- Every step and number is a starting value for the playtest. Changing a step is a `data:` commit; step IDs are not
  saved, so renaming one needs no migration.
- A new machine or a reordered tier 1 can break a step's machine; `validate-config` names it.
- AnalyticsService can later listen for the "tutorial over" log fact (finished or skipped) for the funnel.
