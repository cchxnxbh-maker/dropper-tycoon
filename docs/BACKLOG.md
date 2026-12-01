# Backlog

Ideas and known gaps for later, with an ID that `TODO(B-n)` comments can name. Newest last. When one is done, delete
its line in the same branch.

| ID | What | Why it waits |
| --- | --- | --- |
| B-1 | Count a strike when a handler refuses a request the client could never honestly send (purchase `unknown`, `owned`, `locked`, `tooFar`) | The pipeline has no strike call for handlers yet; refusals are logged |
| B-2 | Draw items on other players' plots within 150 studs (plan section 4.12) | Needs every plot's factory state sent to nearby players; own plot first |
| B-3 | Path-based state patches in ClientStore for the whole save (plan section 4.8) | Only cash and the factory need mirroring in Phase 1 |
| B-4 | Remove the unused `t` package from `wally.toml` and regenerate `wally.lock` on Daniel's PC | Wally cannot run in the cloud container |
| B-5 | Stop a teleporting exploiter from claiming the parkour reward: check the character passed the course on the way up, not only that it stands at the finish | Character positions come from the client; the 5-minute cooldown limits the gain, and climbs under `minSeconds` are not timed (ADR 0025) |
| B-6 | A global leaderboard across servers (OrderedDataStore), with name moderation | The server board covers six players (ADR 0025) |
| B-7 | Real purchase and reward sounds, uploaded and listed in `Config/Assets.luau` | Built-in `rbxasset://` sounds stand in (ADR 0025) |
| B-8 | The Longer Offline and Better Offline Rate perks (ADR 0010) | They change offline earnings, built next (M2 feature 3) (ADR 0028) |
| B-9 | The Unlock Tier 3 perk and perk-unlocked tiers in PrestigeService (ADR 0010) | Tier 3 has no machines yet (ADR 0028) |
