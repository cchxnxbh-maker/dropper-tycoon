--!strict
-- Bonus: the active bonuses that give a player something to do between purchases (ADR 0024). Cash drops appear on
-- the plot, clicking the Boost button fills a meter that doubles the factory for a while, and the parkour course in
-- the middle of the map pays a reward at the top. Every number is a starting value for the balance pass.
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
		-- One drop about a minute, worth 15 seconds of income: a quarter more for a player who takes them all (ADR 0031).
		-- Every 15 to 30 seconds, worth 20, nearly doubled income and left nothing to save up for.
		minSeconds = 45,
		maxSeconds = 75,
		worthSeconds = 15,
		minCash = 10,
		lifeSeconds = 30,
		-- Big enough to see across the plot, and high enough to float clear of the belt's top.
		size = 3,
		height = 4,
		reach = 8,
		inset = 12,
		color = "#FFD54A",
	},
	boost = {
		clicks = 20,
		multiplier = 2,
		seconds = 30,
		-- A boost, then a minute and a half before the meter fills again: a quarter more income for a player who
		-- always boosts (ADR 0031). With no wait, steady clicking kept income doubled all the time.
		cooldownSeconds = 90,
	},
	parkour = {
		centre = { x = 0, z = 0 },
		-- Small platforms, long gaps and tall steps: about nine studs from edge to edge and three and a half up, close to
		-- a default character's limit, so a climb takes a few tries (Daniel found the first course too easy).
		count = 30,
		radius = 21,
		angleStep = 36,
		firstHeight = 3,
		rise = 3.5,
		platformSize = 4,
		platformThickness = 1,
		finishSize = 12,
		reach = 12,
		-- 5 minutes of income, once every 5 minutes (Daniel: less money, more often). At best it doubles income, so the
		-- factory stays the main way to earn.
		worthSeconds = 300,
		minCash = 50,
		cooldownSeconds = 300,
		-- The climb timer (ADR 0025) starts when a character leaves the first platform and stops at the finish. A
		-- climb faster than this is not believed, and a timer older than `timerMaxSeconds` is dropped.
		minSeconds = 15,
		timerMaxSeconds = 900,
		colors = {
			platform = "#7A8CA0",
			finish = "#E3C35A",
		},
	},
}

return Bonus
