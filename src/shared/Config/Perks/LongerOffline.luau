--!strict
-- LongerOffline: the factory pays for longer while the player is away (ADR 0029). Each value multiplies the base cap
-- of `Economy.offline.capHours` (2 hours), so the levels give 4, 6 and 8 hours.
-- Claude's recommendation, accepted by Daniel (ADR 0010); every number is a starting value for the balance pass.
-- Rules: `Config/Schema.luau` and `Logic/Perks.luau`.

local Types = require("../../Types/Config")

local LongerOffline: Types.PerkDef = {
	id = "LongerOffline",
	order = 6,
	effect = "offlineCap",
	values = { 2, 3, 4 },
	costs = { 10, 40, 120 },
}

return LongerOffline
