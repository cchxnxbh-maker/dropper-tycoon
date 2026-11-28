--!strict
-- Fixture: a save at schema version 5, a player who claimed the parkour reward once.
-- Stored fixtures are never edited once published; `tests/shared/Logic/SaveLoad.spec.luau` migrates every one.

return {
	schemaVersion = 5,
	meta = { joins = 4, firstJoin = 1796342400, lastJoin = 1796353200 },
	dev = { testCounter = 0 },
	economy = { cash = 1250 },
	factory = {
		owned = { StarterConveyor = true, BasicCollector = true, CoalDropper = true, CopperDropper = true },
		levels = { CoalDropper = 5 },
	},
	bonus = { parkourClaimedAt = 1796352300 },
}
