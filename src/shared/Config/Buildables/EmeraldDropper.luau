--!strict
-- EmeraldDropper: a dropper on the middle row.
-- Every number is a starting value for the balance pass. Rules: `Config/Schema.luau` and the kind's own file in
-- `Logic/Kinds/Dropper.luau`.

local Types = require("../../Types/Config")

local EmeraldDropper: Types.BuildableDef = {
	id = "EmeraldDropper",
	kind = "Dropper",
	tier = 1,
	price = 200000,
	requires = { "BigCollector" },
	line = "Main",
	params = { itemValue = 180, interval = 3.5, at = 210, perLevel = 2.4 },
	levelPrice = 400000,
}

return EmeraldDropper
