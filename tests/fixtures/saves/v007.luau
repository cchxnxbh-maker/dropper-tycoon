--!strict
-- Fixture: a save at schema version 7, a player on their second cycle with two perks and points left over.
-- Stored fixtures are never edited once published; `tests/shared/Logic/SaveLoad.spec.luau` migrates every one.

return {
	schemaVersion = 7,
	meta = { joins = 14, firstJoin = 1796342400, lastJoin = 1796601600 },
	dev = { testCounter = 0 },
	economy = { cash = 41000, earned = 52000, lifetime = 3150000 },
	factory = {
		owned = { StarterConveyor = true, BasicCollector = true, CoalDropper = true, CopperDropper = true },
		levels = { CoalDropper = 3 },
	},
	bonus = { parkourClaimedAt = 1796600000, parkourBest = 44.1 },
	goals = { done = { ThreeMachines = true, FirstLevel = true } },
	daily = { lastDay = 20796, streak = 2 },
	prestige = { points = 3, awarded = 17, rebirths = 1, perks = { IncomeBoost = 1, HeadStart = 1 } },
}
