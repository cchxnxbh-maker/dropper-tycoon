--!strict
-- Bonus: the rules of the active bonuses (ADR 0024): what a cash drop or the parkour reward pays, filling the boost
-- meter, and where and when the next drop appears. BonusService and ParkourService decide with these; the client uses
-- the same numbers to show the meter and the time left.
--
-- Pure Luau: no clock and no randomness of its own. The caller passes `now` and random numbers in [0, 1).
--
-- State owned: none.
--
-- Usage:
--     local amount = Bonus.worth(FactoryService.getIncomeRate(player), Config.Bonus.drops)
--     local clicks, full = Bonus.click(clicks, Config.Bonus.boost)

local Bonus = {}

--[[
	What a reward pays: some seconds of the factory's income, never less than a floor.
	@param incomeRate cash per second of the player's factory
	@param rule a table with `worthSeconds` and `minCash`, such as `Bonus.drops` or `Bonus.parkour`
	@return the amount, more than 0 when `minCash` is
]]
function Bonus.worth(incomeRate: number, rule: { worthSeconds: number, minCash: number }): number
	return math.max(rule.minCash, math.max(0, incomeRate) * rule.worthSeconds)
end

--[[
	One click on the Boost button.
	@param clicks clicks counted on the meter so far
	@param boost `Bonus.boost` from config
	@return the count after the click, and true when it filled the meter (the count is then 0 again and the boost
	starts)
]]
function Bonus.click(clicks: number, boost: { clicks: number }): (number, boolean)
	local next = clicks + 1
	if next >= boost.clicks then
		return 0, true
	end
	return next, false
end

--[[
	Where the next cash drop appears on a plot.
	@param u a random number in [0, 1) for x
	@param v a random number in [0, 1) for z
	@param baseSize the plot's side length
	@param inset how far drops keep from the edges
	@return x and z in plot studs
]]
function Bonus.dropSpot(u: number, v: number, baseSize: number, inset: number): (number, number)
	local half = math.max(0, baseSize / 2 - inset)
	return -half + u * 2 * half, -half + v * 2 * half
end

--[[
	How long until the next cash drop.
	@param u a random number in [0, 1)
	@param drops `Bonus.drops` from config
	@return seconds, between `minSeconds` and `maxSeconds`
]]
function Bonus.dropDelay(u: number, drops: { minSeconds: number, maxSeconds: number }): number
	local low = math.min(drops.minSeconds, drops.maxSeconds)
	local high = math.max(drops.minSeconds, drops.maxSeconds)
	return low + u * (high - low)
end

--[[
	When the parkour reward can be claimed again.
	@param claimedAt Unix seconds of the last claim; 0 when never claimed
	@param cooldownSeconds `Bonus.parkour.cooldownSeconds`
	@return Unix seconds from which a claim is allowed
]]
function Bonus.parkourReadyAt(claimedAt: number, cooldownSeconds: number): number
	if claimedAt <= 0 then
		return 0
	end
	return claimedAt + cooldownSeconds
end

return Bonus
