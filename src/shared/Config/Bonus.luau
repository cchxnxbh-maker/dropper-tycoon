--!strict
-- Bonus: the active bonuses that give a player something to do between purchases (ADR 0024). Cash drops appear on
-- the plot, clicking the Boost button fills a meter that doubles the factory for a while, and the parkour course in
-- the middle of the map pays a big reward at the top. Every number is a starting value for the balance pass.
-- Ranges and fit are checked by `Config/Schema.luau`.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local Config = require("../Config")
--     local seconds = Config.Bonus.boost.seconds

local Types = require("../Types/Config")

local Bonus: Types.Bonus = {
	drops = {
		minSeconds = 20,
		maxSeconds = 40,
		-- About as much as one cheap purchase is worth waiting for.
		worthSeconds = 20,
		minCash = 10,
		lifeSeconds = 30,
		size = 2,
		height = 2.5,
		reach = 8,
		inset = 12,
		color = "#FFD54A",
	},
	boost = {
		clicks = 20,
		multiplier = 2,
		seconds = 30,
	},
	parkour = {
		centre = { x = 0, z = 0 },
		count = 20,
		radius = 24,
		angleStep = 30,
		firstHeight = 3,
		rise = 2.5,
		platformSize = 7,
		platformThickness = 1,
		finishSize = 12,
		reach = 12,
		-- 15 minutes of income, once every 15 minutes (Daniel's ask; the cooldown keeps the factory the main way to
		-- earn).
		worthSeconds = 900,
		minCash = 100,
		cooldownSeconds = 900,
		colors = {
			platform = "#7A8CA0",
			finish = "#E3C35A",
		},
	},
}

return Bonus
