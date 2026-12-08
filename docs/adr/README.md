# Decision records

Each file records one decision: the context, what we chose, the alternatives and the consequences. To add one, copy
[`0000-template.md`](0000-template.md) to the next number and add a row below. Never edit an accepted decision; write a
new record that supersedes it.

| # | Decision | Status | Decided by |
| --- | --- | --- | --- |
| [0001](0001-record-decisions.md) | Record decisions as short decision records | Accepted | Build plan |
| [0002](0002-server-authoritative-numeric-simulation.md) | Server-authoritative simulation, items as numbers | Accepted | Daniel |
| [0003](0003-profilestore-behind-dataservice.md) | ProfileStore for saves, behind DataService | Accepted | Build plan |
| [0004](0004-rojo-for-code-place-file-for-world.md) | Rojo syncs code; the place file holds the world | Accepted | Build plan |
| [0005](0005-pinned-toolchain-and-packages.md) | Pinned toolchain through Rokit, three Wally packages | Accepted | Build plan |
| [0006](0006-no-service-framework.md) | No service framework | Accepted | Build plan |
| [0007](0007-plain-view-modules-for-ui.md) | UI from plain view modules over a small kit | Accepted | Build plan |
| [0008](0008-lune-tests-with-in-repo-runner.md) | Lune unit tests with an in-repo runner | Accepted | Build plan |
| [0009](0009-v1-game-rules.md) | Version 1 game rules | Accepted | Daniel |
| [0010](0010-prestige-rules.md) | Prestige and rebirth rules | Accepted; unlock and perk count updated by 0028 | Claude's recommendations, accepted by Daniel |
| [0011](0011-thin-remote-wrapper.md) | Thin remote wrapper, one definitions file | Accepted | Build plan |
| [0012](0012-flags-in-code.md) | Flags and tuning in code for v1 | Accepted | Build plan |
| [0013](0013-private-repo-and-single-place.md) | Private repository and a single place | Accepted | Build plan assumptions |
| [0014](0014-dev-and-live-experiences.md) | Separate Dev and Live; Daniel publishes Live | Accepted | Build plan |
| [0015](0015-the-check.md) | How the check runs: Lune command, pre-commit hook, GitHub Actions | Accepted | Claude's recommendation, accepted by Daniel |
| [0016](0016-own-seeded-rng.md) | Our own seeded random generator (xoshiro128**) | Accepted | Claude's recommendation, accepted by Daniel |
| [0017](0017-config-loading-and-validation.md) | How config is loaded, checked and indexed | Accepted | Claude's recommendation, accepted by Daniel |
| [0018](0018-network-layer-details.md) | How the network layer is built (payload rules use Validate instead of `t`, updating 0011) | Accepted | Claude's recommendation, accepted by Daniel |
| [0019](0019-save-data-layer.md) | How saves are loaded, checked and changed | Accepted | Claude's recommendation, accepted by Daniel |
| [0020](0020-plots-streaming-and-dev-panel.md) | The six-plot place: plots built by code, streaming in the Rojo project, a dev panel | Accepted | Claude's recommendation, accepted by Daniel |
| [0021](0021-first-factory.md) | How the first factory works: periodic items, grey boxes by code, pads, in-memory cash | Accepted | Claude's recommendation, accepted by Daniel |
| [0022](0022-balance-tool-and-cash-prediction.md) | The balance tool joins the check; the cash counter is predicted from the client's factory mirror | Accepted | Claude's recommendation, accepted by Daniel |
| [0023](0023-machine-levels-and-winding-line.md) | Machine levels on their pads, a winding 420-stud line, 24 machines and faster pacing | Accepted | Daniel's request after the fun gate; details are Claude's recommendation, accepted by Daniel |
| [0024](0024-active-bonuses.md) | Active bonuses: cash drops, a clicker boost and a parkour course, with two new services | Accepted | Daniel's request after the fun gate; details are Claude's recommendation, accepted by Daniel |
| [0025](0025-engagement-goals-daily-leaderboard.md) | Golden items, purchase effects, goals, a daily streak, parkour times and a leaderboard, with three new services | Accepted | Daniel picked these from Claude's suggestions; details are Claude's recommendation, accepted by Daniel |
| [0026](0026-theme.md) | The theme: an ore and gem foundry | Accepted | Daniel, picking Claude's recommendation |
| [0027](0027-art-built-by-code.md) | Art pass 1: models built by code from config, lighting in the Rojo project | Accepted | Claude's recommendation, accepted by Daniel 2026-12-01 |
| [0028](0028-rebirth-sooner-and-perk-shop.md) | Rebirth sooner (about 16 minutes), a five-perk shop, perks applied inside the factory sim | Accepted | Daniel asked for rebirth sooner; details are Claude's recommendation, accepted by Daniel |
| [0029](0029-offline-earnings.md) | Offline earnings paid on join, a welcome-back screen, the two offline perks | Accepted | ADR 0009 and 0010 rules; details are Claude's recommendation, accepted by Daniel |
| [0030](0030-new-player-tutorial.md) | The new-player tutorial: five steps worked out from the factory, a guide line, Skip | Accepted | Claude's recommendation, accepted by Daniel |
| [0031](0031-economy-rebalance.md) | Economy rebalance: the balance tool counts the bonuses, the boost cools down, three dear levels, small early rewards | Accepted | Daniel's playtest finding; the fix is Claude's recommendation, accepted by Daniel |
| [0032](0032-sound.md) | Sound: free Roblox sounds as config rows, one client sound player with rate and concurrency caps | Accepted | Plan section 4.6; the sounds are Claude's recommendation, changed and accepted by Daniel |
| [0033](0033-settings.md) | Settings: four volume sliders, a menu size, reduced effects, saved per player on the server | Accepted | Plan sections 4.5 and 4.6; details are Claude's recommendation, accepted by Daniel |
| [0034](0034-art-pass-2.md) | Art pass 2: pads, signs, cash drops, the parkour tower and the leaderboard; every colour in the theme file | Proposed | Claude's recommendation, waiting for Daniel's playtest |

"Build plan" means the plan's recommendation, which Daniel accepted when he approved the plan.

## Still open

- **Name.** Needed before the Live experience's page in Phase 4. It gets the next free record number (0035 today).
