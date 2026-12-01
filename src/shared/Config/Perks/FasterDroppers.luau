--!strict
-- FasterDroppers: every dropper drops more often.
-- Claude's recommendation, accepted by Daniel (ADR 0010); every number is a starting value for the balance pass.
-- Rules: `Config/Schema.luau` and `Logic/Perks.luau`.

local Types = require("../../Types/Config")

local FasterDroppers: Types.PerkDef = {
	id = "FasterDroppers",
	order = 2,
	effect = "dropperSpeed",
	values = { 0.9, 0.8, 0.7 },
	costs = { 15, 50, 150 },
}

return FasterDroppers
