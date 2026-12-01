--!strict
-- BetterOfflineRate: the factory pays more of its income while the player is away (ADR 0029). Each value multiplies
-- the base rate of `Economy.offline.rate` (50%), so the levels give 65% and 80%.
-- Claude's recommendation, accepted by Daniel (ADR 0010); every number is a starting value for the balance pass.
-- Rules: `Config/Schema.luau` and `Logic/Perks.luau`.

local Types = require("../../Types/Config")

local BetterOfflineRate: Types.PerkDef = {
	id = "BetterOfflineRate",
	order = 7,
	effect = "offlineRate",
	values = { 1.3, 1.6 },
	costs = { 20, 80 },
	requires = { perk = "LongerOffline", level = 1 },
}

return BetterOfflineRate
