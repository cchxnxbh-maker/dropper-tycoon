--!strict
-- Engagement: goals, the daily streak, the leaderboard, purchase effects (ADR 0025) and the tutorial (ADR 0030), the things that give a player
-- a next step and a reason to come back. Every number is a starting value for the balance pass. Ranges are checked by
-- `Config/Schema.luau`.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local Config = require("../Config")
--     for _, goal in Config.Engagement.goals do ... end

local Types = require("../Types/Config")

-- A reward of some seconds of income, never less than a floor.
local function pay(seconds: number, minCash: number): Types.Reward
	return { worthSeconds = seconds, minCash = minCash }
end

local Engagement: Types.Engagement = {
	-- In order: the HUD shows the first `shownGoals` the player has not done. Each kind counts something the server
	-- knows: "machines" owned, "levels" bought above level 1, "income" in cash per second, "cash" held, "parkour"
	-- climbs (1 once they have climbed it). IDs are saved; never rename one.
	-- Rewards pay `worthSeconds` of income, at least `minCash`. Both are small (ADR 0031): at 20 to 90 seconds each,
	-- the 19 goals paid as much as the factory and made a tier take 11 minutes, not 17. The balance tool pays them too.
	shownGoals = 3,
	goals = {
		{ id = "ThreeMachines", kind = "machines", target = 3, reward = pay(5, 10) },
		{ id = "FirstLevel", kind = "levels", target = 1, reward = pay(5, 10) },
		{ id = "Income10", kind = "income", target = 10, reward = pay(5, 10) },
		{ id = "FiveMachines", kind = "machines", target = 5, reward = pay(5, 20) },
		{ id = "Cash500", kind = "cash", target = 500, reward = pay(5, 30) },
		{ id = "FiveLevels", kind = "levels", target = 5, reward = pay(5, 50) },
		{ id = "Income100", kind = "income", target = 100, reward = pay(10, 100) },
		{ id = "EightMachines", kind = "machines", target = 8, reward = pay(10, 100) },
		{ id = "ClimbParkour", kind = "parkour", target = 1, reward = pay(15, 100) },
		{ id = "TwentyLevels", kind = "levels", target = 20, reward = pay(10, 200) },
		{ id = "Income1K", kind = "income", target = 1000, reward = pay(10, 1000) },
		{ id = "TwelveMachines", kind = "machines", target = 12, reward = pay(10, 1000) },
		{ id = "Income10K", kind = "income", target = 10000, reward = pay(15, 10000) },
		{ id = "FortyLevels", kind = "levels", target = 40, reward = pay(15, 10000) },
		{ id = "SixteenMachines", kind = "machines", target = 16, reward = pay(15, 20000) },
		{ id = "Income100K", kind = "income", target = 100000, reward = pay(15, 100000) },
		{ id = "TwentyMachines", kind = "machines", target = 20, reward = pay(15, 200000) },
		{ id = "Income1M", kind = "income", target = 1000000, reward = pay(15, 1000000) },
		{ id = "AllMachines", kind = "machines", target = 24, reward = pay(20, 2000000) },
	},
	-- Goals are checked this often for each player.
	goalChecksPerSecond = 1,
	daily = {
		-- Day 1, 2, ... of a streak; a streak past the last day keeps paying the last. The same for everyone, never
		-- random and never paid for.
		rewards = {
			pay(60, 20),
			pay(90, 50),
			pay(120, 100),
			pay(180, 200),
			pay(240, 500),
			pay(300, 1000),
			pay(420, 2000),
		},
		-- Paid this long after joining, so the factory is built and the player sees it arrive.
		delaySeconds = 5,
	},
	leaderboard = {
		-- The board stands in the middle of the map beside the parkour tower, facing both ways.
		centre = { x = 0, z = 40 },
		width = 30,
		height = 18,
		lift = 2,
		-- Rows shown; the server holds at most `Plots.count` players.
		rows = 6,
		updateSeconds = 2,
		color = "#2F3B45",
	},
	effects = {
		-- A purchase: a burst of particles at the pad, a short camera shake, and a sound.
		particles = 40,
		particleColor = "#FFE07A",
		shakeStuds = 0.35,
		shakeSeconds = 0.25,
		-- Floating "+$" over the collector: one each `popSeconds`, rising `popRise` studs as it fades.
		popSeconds = 1,
		popRise = 6,
	},
	-- The new-player tutorial (ADR 0030). Steps in order; the current step is the first one not finished, so a step
	-- done early is never asked for again. Each step points at its machine's pad. The first three pads are free, so a
	-- new player owns a working dropper within seconds; the reward for three machines pays for step 4, and step 5 is the
	-- first save-up, about 40 seconds (ADR 0031). IDs name the step's text in `Strings.Tutorial`; they are not saved.
	tutorial = {
		steps = {
			{ id = "Belt", kind = "owns", buildable = "StarterConveyor" },
			{ id = "Furnace", kind = "owns", buildable = "BasicCollector" },
			{ id = "Dropper", kind = "owns", buildable = "CoalDropper" },
			{ id = "Upgrade", kind = "level", buildable = "CoalDropper", level = 2 },
			{ id = "NextDropper", kind = "owns", buildable = "CopperDropper" },
		},
		-- How often the server checks each player's step.
		checksPerSecond = 4,
		-- How long the "well done" card stays after the last step.
		finishSeconds = 5,
	},
}

return Engagement
