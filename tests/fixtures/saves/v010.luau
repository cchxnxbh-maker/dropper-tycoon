--!strict
-- Fixture: a save at schema version 10, a player who turned the music down, the UI up and effects off.
-- Stored fixtures are never edited once published; `tests/shared/Logic/SaveLoad.spec.luau` migrates every one.

return {
	schemaVersion = 10,
	meta = { joins = 3, firstJoin = 1796860800, lastJoin = 1796868000 },
	dev = { testCounter = 0 },
	economy = { cash = 900, earned = 1500, lifetime = 1500 },
	factory = {
		owned = { StarterConveyor = true, BasicCollector = true, CoalDropper = true, CopperDropper = true },
		levels = { CoalDropper = 2 },
	},
	bonus = { parkourClaimedAt = 0, parkourBest = 0 },
	goals = { done = { ThreeMachines = true, FirstLevel = true } },
	daily = { lastDay = 20798, streak = 2 },
	prestige = { points = 0, awarded = 0, rebirths = 0, perks = {} },
	offline = { lastSeen = 1796867000 },
	tutorial = { done = true },
	settings = { master = 90, music = 40, sfx = 100, ui = 75, uiScale = 120, reducedEffects = true },
}
