--!strict
-- IncomeBoost: the first perk most players buy: more cash from every item.
-- Claude's recommendation, accepted by Daniel (ADR 0010); every number is a starting value for the balance pass.
-- Rules: `Config/Schema.luau` and `Logic/Perks.luau`.

local Types = require("../../Types/Config")

local IncomeBoost: Types.PerkDef = {
	id = "IncomeBoost",
	order = 1,
	effect = "income",
	values = { 1.5, 2, 2.5, 3, 3.5 },
	costs = { 10, 25, 60, 150, 400 },
}

return IncomeBoost
