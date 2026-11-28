--!strict
-- Daily: the login streak (ADR 0025). Days are whole UTC days of server time. A player paid yesterday who comes back
-- today keeps the streak and adds a day; one who missed a day starts again at day 1. The reward grows with the streak
-- and is the same for everyone: never random, never paid for.
--
-- Pure Luau: the caller passes the day. State owned: none.
--
-- Usage:
--     local due, streak = Daily.next(save.daily.lastDay, save.daily.streak, Daily.dayOf(os.time()))
--     if due then local amount = Daily.reward(streak, Config.Engagement.daily.rewards, income) end

local Types = require("../Types/Config")

local Daily = {}

Daily.DAY_SECONDS = 86400 -- const: seconds in a day

--[[
	@param unix server Unix seconds
	@return the UTC day number
]]
function Daily.dayOf(unix: number): number
	return unix // Daily.DAY_SECONDS
end

--[[
	Whether today's reward is due, and the streak it pays.
	@param lastDay the day last paid; 0 when never
	@param streak the streak then
	@param today the day now
	@return true when due, and the streak after paying (unchanged when not due)
]]
function Daily.next(lastDay: number, streak: number, today: number): (boolean, number)
	if lastDay >= today then
		return false, streak
	elseif lastDay == today - 1 and streak > 0 then
		return true, streak + 1
	end
	return true, 1
end

--[[
	What a day of the streak pays.
	@param streak the streak, 1 or more
	@param rewards `Engagement.daily.rewards`, one per day; a longer streak pays the last
	@param incomeRate the factory's cash per second
	@return the amount; 0 when `rewards` is empty
]]
function Daily.reward(streak: number, rewards: { Types.Reward }, incomeRate: number): number
	if #rewards == 0 then
		return 0
	end
	local rule = rewards[math.clamp(streak, 1, #rewards)]
	return math.max(rule.minCash, math.max(0, incomeRate) * rule.worthSeconds)
end

return Daily
