--!strict
-- HeadStart: each new cycle starts with cash in hand, so the first pads go fast.
-- Claude's recommendation, accepted by Daniel (ADR 0010); every number is a starting value for the balance pass.
-- Rules: `Config/Schema.luau` and `Logic/Perks.luau`.

local Types = require("../../Types/Config")

local HeadStart: Types.PerkDef = {
	id = "HeadStart",
	order = 3,
	effect = "startCash",
	values = { 1000, 25000 },
	costs = { 10, 40 },
}

return HeadStart
