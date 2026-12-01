--!strict
-- PointBooster: more prestige points from every rebirth.
-- Claude's recommendation, accepted by Daniel (ADR 0010); every number is a starting value for the balance pass.
-- Rules: `Config/Schema.luau` and `Logic/Perks.luau`.

local Types = require("../../Types/Config")

local PointBooster: Types.PerkDef = {
	id = "PointBooster",
	order = 5,
	effect = "points",
	values = { 1.1, 1.2 },
	costs = { 50, 200 },
	requires = { perk = "IncomeBoost", level = 2 },
}

return PointBooster
