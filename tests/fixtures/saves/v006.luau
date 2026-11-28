--!strict
-- Fixture: a save at schema version 6, a player on a three-day streak who has finished two goals and the parkour.
-- Stored fixtures are never edited once published; `tests/shared/Logic/SaveLoad.spec.luau` migrates every one.

return {
	schemaVersion = 6,
	meta = { joins = 9, firstJoin = 1796342400, lastJoin = 1796515200 },
	dev = { testCounter = 0 },
	economy = { cash = 5400 },
	factory = {
		owned = { StarterConveyor = true, BasicCollector = true, CoalDropper = true, CopperDropper = true },
		levels = { CoalDropper = 6 },
	},
	bonus = { parkourClaimedAt = 1796515000, parkourBest = 48.3 },
	goals = { done = { ThreeMachines = true, FirstLevel = true } },
	daily = { lastDay = 20793, streak = 3 },
}
