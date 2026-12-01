--!strict
-- BargainBuilder: machines and their levels cost less.
-- Claude's recommendation, accepted by Daniel (ADR 0010); every number is a starting value for the balance pass.
-- Rules: `Config/Schema.luau` and `Logic/Perks.luau`.

local Types = require("../../Types/Config")

local BargainBuilder: Types.PerkDef = {
	id = "BargainBuilder",
	order = 4,
	effect = "discount",
	values = { 0.9, 0.8 },
	costs = { 30, 120 },
	requires = { perk = "IncomeBoost", level = 2 },
}

return BargainBuilder
