--!strict
-- Fixture: a save at schema version 9, a player who finished the tutorial and is partway through their first cycle.
-- Stored fixtures are never edited once published; `tests/shared/Logic/SaveLoad.spec.luau` migrates every one.

return {
	schemaVersion = 9,
	meta = { joins = 2, firstJoin = 1796860800, lastJoin = 1796864400 },
	dev = { testCounter = 0 },
	economy = { cash = 140, earned = 260, lifetime = 260 },
	factory = {
		owned = { StarterConveyor = true, BasicCollector = true, CoalDropper = true, CopperDropper = true },
		levels = { CoalDropper = 2 },
	},
	bonus = { parkourClaimedAt = 0, parkourBest = 0 },
	goals = { done = { ThreeMachines = true, FirstLevel = true } },
	daily = { lastDay = 20797, streak = 1 },
	prestige = { points = 0, awarded = 0, rebirths = 0, perks = {} },
	offline = { lastSeen = 1796864000 },
	tutorial = { done = true },
}
