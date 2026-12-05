--!strict
-- RebirthBalance: plays several rebirth cycles in a row and checks them against `Economy.rebirth` (ADR 0010, ADR
-- 0028). Each cycle is `Balance.play` with the perks bought so far; the player rebirths the moment it is allowed, then
-- spends the points on the cheapest perks the shop offers. `lune run balance` runs it after the fresh-factory check.
--
-- Pure Luau. State owned: none.
--
-- Usage:
--     local cycles = RebirthBalance.run(Config)
--     for _, problem in RebirthBalance.problems(cycles, Config.Economy) do print(problem) end

local Balance = require("./Balance")
local Perks = require("./Perks")
local Prestige = require("./Prestige")
local Types = require("../Types/Config")

-- One rebirth cycle.
export type Cycle = {
	-- Seconds from the cycle's start to the rebirth, or to the time limit.
	seconds: number,
	-- True when the rebirth unlocked before the time limit.
	unlocked: boolean,
	peakCash: number,
	-- Points the rebirth paid.
	gain: number,
	-- Perk levels bought with them, like "IncomeBoost 1", in order.
	bought: { string },
}

local RebirthBalance = {}

--[[
	Plays `Economy.rebirth.cycles` rebirth cycles in a row (ADR 0028). Each cycle starts fresh with the perks bought so
	far, buys the cheapest thing as `run` does, and rebirths the moment it is allowed. The points it pays then buy the
	cheapest perks the shop offers, one at a time, until none is affordable.
	@param config the config, or a test copy with the same fields
	@return one entry per cycle, in order; it stops early when a cycle never unlocks a rebirth
]]
function RebirthBalance.run(config: Balance.Inputs): { Cycle }
	local rules = config.Economy.rebirth
	local perkLevels: { [string]: number } = {}
	local points = 0
	local awarded = 0
	local lifetime = 0
	local cycles: { Cycle } = {}
	-- Goals stay done across rebirths, so each pays once.
	local goalsDone: { [string]: boolean } = {}
	for _ = 1, rules.cycles do
		local effects = Perks.effects(perkLevels, config.Perks)
		local report =
			Balance.play(config, { effects = effects, untilEarned = rules.unlockCash, goalsDone = goalsDone })
		lifetime += report.earned
		local gain = if report.finished then Prestige.gain(lifetime, awarded, effects.points, rules) else 0
		awarded = Prestige.totalPoints(lifetime, rules)
		points += gain
		local bought: { string } = {}
		while true do
			local cheapest: Perks.Offer? = nil
			for _, id in Perks.shopOrder(config.Perks) do
				local offer = Perks.offer(id, perkLevels, config.Perks)
				if
					offer
					and Perks.check(id, perkLevels, points, config.Perks) == nil
					and (cheapest == nil or offer.cost < cheapest.cost)
				then
					cheapest = offer
				end
			end
			if cheapest == nil then
				break
			end
			points -= cheapest.cost
			perkLevels[cheapest.id] = cheapest.level
			table.insert(bought, `{cheapest.id} {cheapest.level}`)
		end
		table.insert(cycles, {
			seconds = report.seconds,
			unlocked = report.finished,
			peakCash = report.peakCash,
			gain = gain,
			bought = bought,
		})
		if not report.finished then
			break
		end
	end
	return cycles
end

--[[
	Compares a run of rebirth cycles with the rebirth targets.
	@param cycles from `RebirthBalance.run`
	@param economy the economy config, with `rebirth` and `maxCash`
	@return one readable line per broken target, empty when they hold
]]
function RebirthBalance.problems(cycles: { Cycle }, economy: Types.Economy): { string }
	local problems: { string } = {}
	local target = economy.rebirth.firstMinutes
	local first = cycles[1]
	if first then
		local minutes = first.seconds / 60 -- const: seconds to minutes
		if not first.unlocked then
			table.insert(problems, "the first rebirth never unlocks: lower Economy.rebirth.unlockCash")
		elseif minutes < target.min or minutes > target.max then
			table.insert(
				problems,
				`the first rebirth unlocks at {string.format("%.1f", minutes)} min, outside Economy.rebirth.firstMinutes ({target.min} to {target.max})`
			)
		end
	end
	for index, cycle in cycles do
		if index > 1 and not cycle.unlocked then
			table.insert(problems, `rebirth cycle {index} never unlocks a rebirth`)
		end
		if cycle.peakCash >= economy.maxCash then
			table.insert(problems, `rebirth cycle {index} reached Economy.maxCash (ADR 0009)`)
		end
	end
	return problems
end

return RebirthBalance
