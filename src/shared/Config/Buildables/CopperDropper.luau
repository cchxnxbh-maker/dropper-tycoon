--!strict
-- CopperDropper: the second dropper.
-- Every number is a starting value for the balance pass. Rules: `Config/Schema.luau` and the kind's own file in
-- `Logic/Kinds/Dropper.luau`.

local Types = require("../../Types/Config")

local CopperDropper: Types.BuildableDef = {
	id = "CopperDropper",
	kind = "Dropper",
	tier = 1,
	price = 120,
	requires = { "CoalDropper" },
	line = "Main",
	params = { itemValue = 3, interval = 2.5, at = 390, perLevel = 2.4 },
	levelPrice = 240,
}

return CopperDropper
