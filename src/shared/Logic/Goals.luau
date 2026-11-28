--!strict
-- Goals: the rules of the goals list (ADR 0025). A goal is done when the number it counts reaches its target; the HUD
-- shows the first few the player has not done, in config order. GoalService checks these and pays; the client uses
-- the same functions to show progress.
--
-- Pure Luau. State owned: none.
--
-- Usage:
--     local stats = Goals.stats(owned, levels, incomeRate, cash, parkourBest)
--     for _, goal in Goals.reached(Config.Engagement.goals, done, stats) do ... end

local Types = require("../Types/Config")

-- What goals count, worked out from the player's state.
export type Stats = { machines: number, levels: number, income: number, cash: number, parkour: number }

local Goals = {}

local function sortedKeys(map: { [string]: any }): { string }
	local keys: { string } = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

--[[
	The numbers goals count.
	@param owned the IDs the player owns
	@param levels saved levels by machine ID; a machine not listed is at level 1
	@param incomeRate the factory's cash per second
	@param cash the cash the player holds
	@param parkourBest the player's best climb in seconds; 0 when they never finished
	@return the stats
]]
function Goals.stats(
	owned: { [string]: boolean },
	levels: { [string]: number },
	incomeRate: number,
	cash: number,
	parkourBest: number
): Stats
	local machines = 0
	for _, id in sortedKeys(owned) do
		if owned[id] then
			machines += 1
		end
	end
	local bought = 0
	for _, id in sortedKeys(levels) do
		bought += math.max(0, levels[id] - 1)
	end
	return {
		machines = machines,
		levels = bought,
		income = incomeRate,
		cash = cash,
		parkour = if parkourBest > 0 then 1 else 0,
	}
end

--[[
	How far a goal has got.
	@param goal the goal
	@param stats from `Goals.stats`
	@return the counted number, never more than the target
]]
function Goals.value(goal: Types.Goal, stats: Stats): number
	return math.min(goal.target, (stats :: any)[goal.kind] or 0)
end

--[[
	The goals to show: the first `count` not done, in order.
	@param goals `Engagement.goals`
	@param done the IDs done
	@param count how many to show
	@return the goals, at most `count`; empty when every goal is done
]]
function Goals.current(goals: { Types.Goal }, done: { [string]: boolean }, count: number): { Types.Goal }
	local list: { Types.Goal } = {}
	for _, goal in goals do
		if #list >= count then
			break
		end
		if not done[goal.id] then
			table.insert(list, goal)
		end
	end
	return list
end

--[[
	The goals not done yet whose target is reached now. Every goal counts, not only those shown, so a player who jumps
	ahead is paid for all of them.
	@param goals `Engagement.goals`
	@param done the IDs done
	@param stats from `Goals.stats`
	@return the goals to mark done and pay, in order
]]
function Goals.reached(goals: { Types.Goal }, done: { [string]: boolean }, stats: Stats): { Types.Goal }
	local list: { Types.Goal } = {}
	for _, goal in goals do
		if not done[goal.id] and Goals.value(goal, stats) >= goal.target then
			table.insert(list, goal)
		end
	end
	return list
end

return Goals
