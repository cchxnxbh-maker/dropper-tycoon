--!strict
-- Fixture: a save at schema version 8, a player on their third cycle with an offline perk, last seen a while ago.
-- Stored fixtures are never edited once published; `tests/shared/Logic/SaveLoad.spec.luau` migrates every one.

return {
	schemaVersion = 8,
	meta = { joins = 21, firstJoin = 1796342400, lastJoin = 1796688000 },
	dev = { testCounter = 0 },
	economy = { cash = 9500, earned = 12000, lifetime = 6400000000 },
	factory = {
		owned = { StarterConveyor = true, BasicCollector = true, CoalDropper = true },
		levels = {},
	},
	bonus = { parkourClaimedAt = 1796687000, parkourBest = 39.8 },
	goals = { done = { ThreeMachines = true, FirstLevel = true } },
	daily = { lastDay = 20797, streak = 3 },
	prestige = { points = 5, awarded = 40, rebirths = 2, perks = { IncomeBoost = 2, LongerOffline = 1 } },
	offline = { lastSeen = 1796690400 },
}
