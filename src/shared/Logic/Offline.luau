--!strict
-- Offline: what a factory earns while its owner is away (plan section 2, ADR 0009, ADR 0029). Items are numbers, so the
-- pay is a formula: the factory's income rate, times the away time up to a cap, times a share of the rate. The
-- Longer Offline and Better Offline Rate perks multiply the cap and the share. Absences shorter than
-- `minSeconds` pay nothing, so a quick rejoin shows no screen.
--
-- The income rate is worked out from the saved factory (owned machines, their levels and the perk effects), the same
-- way FactoryService builds its sim, so the server can pay on join before the running factory is rebuilt. The
-- clicker boost and bonuses are not counted: they need the player.
--
-- Pure Luau: the caller passes the times. State owned: none.
--
-- Usage:
--     local rate = Offline.incomeRate(save.factory, effects, Config)
--     local payout = Offline.payout(Offline.away(save.offline.lastSeen, os.time()), rate, Config.Economy.offline, effects)
--     if payout.amount > 0 then ... end

local FactoryLayout = require("./FactoryLayout")
local FactorySim = require("./FactorySim")
local Levels = require("./Levels")
local Perks = require("./Perks")
local Types = require("../Types/Config")

-- What one return pays, and the numbers the welcome-back screen shows.
export type Payout = {
	-- Cash paid; 0 when the absence was too short, the factory makes nothing, or the player never left before.
	amount: number,
	-- Seconds the player was away.
	away: number,
	-- Seconds paid for: the away time, up to the cap.
	paidSeconds: number,
	-- The cap and the share of income paid, after perks.
	capSeconds: number,
	share: number,
}

-- The parts of the config the income rate needs.
export type Inputs = {
	Buildables: { [string]: Types.BuildableDef },
	Factory: Types.Factory,
	Economy: Types.Economy,
	Tuning: Types.Tuning,
}

local HOUR = 3600 -- const: seconds in an hour

local Offline = {}

--[[
	How long the player was away.
	@param lastSeen server Unix seconds when they were last seen playing; 0 when never
	@param now server Unix seconds now
	@return seconds away; 0 when never seen, or when the clock reads earlier than `lastSeen`
]]
function Offline.away(lastSeen: number, now: number): number
	if lastSeen <= 0 then
		return 0
	end
	return math.max(0, now - lastSeen)
end

--[[
	The cap and the share of income paid while away, after perks.
	@param rules `Economy.offline`
	@param effects the player's perk effects
	@return the cap in seconds, and the share (0 to 1)
]]
function Offline.limits(rules: Types.Offline, effects: Perks.Effects): (number, number)
	return rules.capHours * HOUR * effects.offlineCap, math.clamp(rules.rate * effects.offlineRate, 0, 1)
end

--[[
	What a return pays.
	@param away seconds away, from `Offline.away`
	@param incomeRate the factory's cash per second, from `Offline.incomeRate`
	@param rules `Economy.offline`
	@param effects the player's perk effects
	@return the payout; its amount is whole cash, rounded down, and 0 below `rules.minSeconds`
]]
function Offline.payout(away: number, incomeRate: number, rules: Types.Offline, effects: Perks.Effects): Payout
	local capSeconds, share = Offline.limits(rules, effects)
	local seconds = math.max(0, away)
	local paidSeconds = math.min(seconds, capSeconds)
	local amount = 0
	if seconds >= rules.minSeconds and incomeRate > 0 then
		amount = math.floor(incomeRate * paidSeconds * share)
	end
	return { amount = amount, away = seconds, paidSeconds = paidSeconds, capSeconds = capSeconds, share = share }
end

--[[
	The saved factory's income rate, as FactoryService's sim would run it.
	@param factory the save's `factory` section: owned machine IDs and levels
	@param effects the player's perk effects (income and dropper speed count)
	@param config the config, or a test copy with the same fields
	@return cash per second; 0 when the line does not run (no conveyor or no collector)
]]
function Offline.incomeRate(
	factory: { owned: { [string]: boolean }, levels: { [string]: number } },
	effects: Perks.Effects,
	config: Inputs
): number
	local ids: { string } = {}
	for id, owned in factory.owned do
		if owned then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local sim =
		FactorySim.new(Levels.defs(config.Buildables, ids, factory.levels, config.Economy.levels.maxLevel) :: { any }, {
			length = FactoryLayout.length(config.Factory),
			rate = config.Tuning.Timing.simRate,
			tick = 0,
			golden = config.Economy.golden,
			income = effects.income,
			dropperSpeed = effects.dropperSpeed,
		})
	return FactorySim.incomeRate(sim)
end

--[[
	A duration split for the screen.
	@param seconds 0 or more
	@return whole hours, and the whole minutes left over
]]
function Offline.clock(seconds: number): (number, number)
	local minutes = math.floor(math.max(0, seconds) / 60) -- const: seconds to minutes
	return minutes // 60, minutes % 60 -- const: minutes in an hour
end

return Offline
