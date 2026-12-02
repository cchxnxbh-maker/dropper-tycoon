--!strict
-- Balance: plays a fresh factory from config alone and reports how long each purchase takes (plan section 5.2, guard
-- 3; ADR 0022).
--
-- The simulated player starts with no cash and no machines, stands on every pad at once and buys the cheapest thing
-- any pad sells the moment they can afford it: a new machine or a machine's next level (ADR 0023; ties go to new
-- machines, then the lower ID). Walking takes no time, so real waits are a little longer. Every step runs the real
-- `FactorySim`, rebuilt after each purchase exactly as the server does, so the numbers are the game's numbers. The run
-- ends when every machine is owned; levels left unbought then do not count. The player is an active one (ADR 0031):
-- they take every cash drop and keep the boost going, so income is multiplied by `Logic/Bonus.activeIncome` of the
-- `Bonus` config when the inputs carry one, and goal rewards are paid once a second as GoalService pays them when the
-- inputs carry `Engagement`. `problems` compares the result with the pacing targets in
-- `Economy.pacing`.
-- `play` runs one cycle with perks, for `Logic/RebirthBalance` (ADR 0028).
--
-- Pure Luau. State owned: none.
--
-- Usage:
--     local report = Balance.run(Config)
--     for _, problem in Balance.problems(report, Config.Economy) do print(problem) end

local Bonus = require("./Bonus")
local FactoryLayout = require("./FactoryLayout")
local FactorySim = require("./FactorySim")
local Goals = require("./Goals")
local Levels = require("./Levels")
local Perks = require("./Perks")
local Purchase = require("./Purchase")
local Types = require("../Types/Config")

export type Buy = {
	id: string,
	price: number,
	-- True for a level of a machine already owned, and the level it reached.
	upgrade: boolean,
	level: number,
	-- Seconds from the start of the game to this purchase.
	at: number,
	-- Seconds since the previous purchase (or the start).
	waited: number,
	-- Cash per second after this purchase.
	rate: number,
}

export type Report = {
	buys: { Buy },
	-- True when every machine was bought before the time limit.
	finished: boolean,
	-- Seconds from the start to the last purchase, or to the time limit.
	seconds: number,
	-- Most cash held at any moment.
	peakCash: number,
	-- Machines never bought before the time limit, sorted.
	unbought: { string },
	-- Cash the factory made, not counting any start cash.
	earned: number,
}

-- The parts of `Config` this module reads.
export type Inputs = {
	Buildables: { [string]: Types.BuildableDef },
	Factory: Types.Factory,
	Economy: Types.Economy,
	Tuning: Types.Tuning,
	Perks: { [string]: Types.PerkDef },
	-- The active bonuses; without them the player earns from the factory alone.
	Bonus: Types.Bonus?,
	-- The goals list; with it, the player is paid each goal's reward when they reach it, as GoalService pays.
	Engagement: Types.Engagement?,
}

local Balance = {}

-- The cheapest thing any pad sells now, or nil when nothing is left.
local function nextBuy(
	owned: { [string]: boolean },
	levels: { [string]: number },
	rules: Levels.Rules,
	config: Inputs,
	ids: { string }
): Purchase.Offer?
	local best: Purchase.Offer? = nil
	for _, offer in Purchase.offers(owned, levels, config.Buildables, ids, rules) do
		if
			best == nil
			or offer.price < best.price
			or (offer.price == best.price and best.upgrade and not offer.upgrade)
		then
			best = offer
		end
	end
	return best
end

local function allOwned(owned: { [string]: boolean }, ids: { string }): boolean
	for _, id in ids do
		if not owned[id] then
			return false
		end
	end
	return true
end

-- One cycle's options: the perk effects in force, and when it ends. With `untilEarned`, the player keeps buying levels
-- after every machine is owned and the cycle ends once it has earned that much; without, it ends when every machine is
-- owned.
-- `goalsDone` carries the goals already done from earlier cycles (a rebirth keeps them); it is filled in as goals are
-- reached.
export type PlayOptions = { effects: Perks.Effects?, untilEarned: number?, goalsDone: { [string]: boolean }? }

--[[
	Plays one cycle from an empty factory.
	@param config the config, or a test copy with the same fields
	@param options the perk effects in force, and the earnings that end the cycle (nil: owning every machine ends it)
	@return what was bought when, and how it ended
]]
function Balance.play(config: Inputs, options: PlayOptions): Report
	local buildables = config.Buildables
	local ids = Purchase.sortedIds(buildables)
	local rate = config.Tuning.Timing.simRate
	local length = FactoryLayout.length(config.Factory)
	local limitSteps = config.Economy.pacing.maxTotalMinutes * 60 * 2 * rate -- const: minutes to seconds, run to twice the target
	local effects = options.effects or Perks.effects({}, {})
	local rules = Levels.withDiscount(config.Economy.levels, effects.discount)
	local untilEarned = options.untilEarned
	local active = if config.Bonus then Bonus.activeIncome(config.Bonus.boost, config.Bonus.drops) else 1
	local owned: { [string]: boolean } = {}
	local levels: { [string]: number } = {}
	local ownedIds: { string } = {}
	local function build(tick: number, starts: { [string]: number }?): FactorySim.Sim
		local defs: { any } = Levels.defs(buildables, ownedIds, levels)
		return FactorySim.new(defs, {
			length = length,
			rate = rate,
			tick = tick,
			starts = starts,
			golden = config.Economy.golden,
			income = effects.income * active,
			dropperSpeed = effects.dropperSpeed,
		})
	end
	local sim = build(0, nil)
	local cash = effects.startCash
	local earned = 0
	local peak = cash
	local lastBuy = 0
	local buys: { Buy } = {}
	local goalsDone = options.goalsDone or {}
	-- Goal rewards pay some seconds of the factory's own income, without the active bonuses, as GoalService does.
	local function payGoals()
		local engagement = config.Engagement
		if engagement == nil then
			return
		end
		local income = FactorySim.incomeRate(sim) / active
		local stats = Goals.stats(owned, levels, income, cash, 0)
		for _, goal in Goals.reached(engagement.goals, goalsDone, stats) do
			goalsDone[goal.id] = true
			local amount = Bonus.worth(income, goal.reward)
			earned += amount
			cash = math.min(config.Economy.maxCash, cash + amount)
		end
	end
	local function done(): boolean
		if untilEarned then
			return earned >= untilEarned
		end
		return allOwned(owned, ids)
	end

	while sim.tick <= limitSteps and not done() do
		-- Buy everything affordable on this step before the next one runs, as standing on the pads would.
		local offer = nextBuy(owned, levels, rules, config, ids)
		while offer and cash >= offer.price do
			cash -= offer.price
			if offer.upgrade then
				levels[offer.id] = offer.level
			else
				owned[offer.id] = true
				table.insert(ownedIds, offer.id)
			end
			sim = build(sim.tick, FactorySim.starts(sim))
			local now = sim.tick / rate
			table.insert(buys, {
				id = offer.id,
				price = offer.price,
				upgrade = offer.upgrade,
				level = offer.level,
				at = now,
				waited = now - lastBuy,
				rate = FactorySim.incomeRate(sim),
			})
			lastBuy = now
			if untilEarned == nil and allOwned(owned, ids) then
				break
			end
			offer = nextBuy(owned, levels, rules, config, ids)
		end
		if untilEarned == nil and (offer == nil or allOwned(owned, ids)) then
			break
		end
		local step = FactorySim.step(sim)
		earned += step
		cash = math.min(config.Economy.maxCash, cash + step)
		if sim.tick % rate == 0 then
			payGoals()
		end
		peak = math.max(peak, cash)
	end

	local unbought: { string } = {}
	for _, id in ids do
		if not owned[id] then
			table.insert(unbought, id)
		end
	end
	local finished = if untilEarned then earned >= untilEarned else #unbought == 0
	return {
		buys = buys,
		finished = finished,
		seconds = if untilEarned then sim.tick / rate elseif finished then lastBuy else sim.tick / rate,
		peakCash = peak,
		unbought = unbought,
		earned = earned,
	}
end

--[[
	Plays a fresh factory, with no perks, until every machine is owned or `Economy.pacing.maxTotalMinutes` doubles.
	@param config the config, or a test copy with the same fields
	@return what was bought when, and how it ended
]]
function Balance.run(config: Inputs): Report
	return Balance.play(config, {})
end

--[[
	Compares a report with the pacing targets.
	@param report from `Balance.run`
	@param economy the economy config, with `pacing` and `maxCash`
	@return one readable line per broken target, empty when the pacing holds
]]
function Balance.problems(report: Report, economy: Types.Economy): { string }
	local problems: { string } = {}
	local pacing = economy.pacing
	if not report.finished then
		table.insert(problems, `never bought {table.concat(report.unbought, ", ")}: the factory stalls`)
	end
	for _, buy in report.buys do
		if buy.waited > pacing.maxWaitSeconds then
			table.insert(
				problems,
				`{buy.id}: waited {math.round(buy.waited)} s, more than Economy.pacing.maxWaitSeconds ({pacing.maxWaitSeconds} s)`
			)
		end
	end
	local average = report.seconds / math.max(#report.buys, 1)
	if report.finished and average < pacing.minAverageWaitSeconds then
		table.insert(
			problems,
			`a purchase every {string.format("%.1f", average)} s on average, less than Economy.pacing.minAverageWaitSeconds ({pacing.minAverageWaitSeconds} s): there is always something to buy`
		)
	end
	local minutes = report.seconds / 60 -- const: seconds to minutes
	if report.finished and minutes > pacing.maxTotalMinutes then
		table.insert(
			problems,
			`buying everything took {string.format("%.1f", minutes)} min, more than Economy.pacing.maxTotalMinutes ({pacing.maxTotalMinutes})`
		)
	end
	if report.finished and minutes < pacing.minTotalMinutes then
		table.insert(
			problems,
			`buying everything took {string.format("%.1f", minutes)} min, less than Economy.pacing.minTotalMinutes ({pacing.minTotalMinutes})`
		)
	end
	if report.peakCash >= economy.maxCash then
		table.insert(problems, "cash reached Economy.maxCash in one cycle (ADR 0009)")
	end
	return problems
end

return Balance
