--!strict
-- FactorySim: the factory as numbers (plan sections 4.1 and 4.3, ADR 0002, ADR 0021).
--
-- One sim is one player's production line. It is built from the machines they own: each kind adds itself to the line
-- (`Logic/Kinds/`), then the sim works out, per dropper, what one item is worth when it reaches the collector and how
-- many steps it travels. Items are never stored. A dropper drops on every step that is a multiple of its interval
-- (counted from step 0, so every machine with the same interval drops together), and the item arrives a fixed number
-- of steps later. So the step at which cash arrives is a formula, a step costs no tables, and the client can draw the
-- same items from the same numbers without the server sending any.
--
-- Golden items (ADR 0025): in every run of `golden.every` drops from one dropper, exactly one is golden and worth
-- `golden.multiplier` times as much. Which one is picked by a hash of the dropper's ID and the run's number, so it looks
-- random but the server, the client and the balance tool all agree, and the income rate stays an exact average.
--
-- The line runs only with a conveyor and a collector. A dropper that joins a running line starts dropping from the
-- step it joined, recorded in `starts`; rebuilding after a purchase keeps the earlier machines' starts, so items
-- already on the belt still arrive.
--
-- Pure Luau: no Roblox APIs and no clock. The caller counts steps. Lune tests it.
--
-- State owned: each sim's step counter and its built line.
--
-- Usage:
--     local sim = FactorySim.new(defs, { length = 90, rate = 10, tick = 0, starts = nil })
--     local earned = FactorySim.step(sim)          -- once per fixed step
--     local paid = FactorySim.skip(sim, seconds)    -- time past the catch-up cap, paid by formula
--     local n = FactorySim.countAt(sim, tick, 40)   -- items on the belt at a moment, without listing them

local KindTypes = require("./KindTypes")
local Kinds = require("./Kinds")

export type Dropper = {
	id: string,
	-- Studs along the conveyor where it drops.
	at: number,
	-- What one of its items is worth on arrival, after upgraders and the collector.
	value: number,
	intervalTicks: number,
	travelTicks: number,
	-- Step from which it drops. It drops on steps at or after this that are multiples of `intervalTicks`.
	startTick: number,
	-- Picks which drops are golden; from the ID.
	seed: number,
}

export type Sim = {
	rate: number,
	length: number,
	tick: number,
	running: boolean,
	speed: number,
	droppers: { Dropper },
	-- Cash per second while running, the exact average of what `step` pays.
	incomeRate: number,
	-- Fraction of a step left over by `skip`, carried to the next call.
	skipCarry: number,
	-- One drop in this many is golden; 0 when there are no golden items.
	goldenEvery: number,
	-- What a golden item adds, as a multiple of a plain one: the golden multiplier less 1.
	goldenBonus: number,
}

export type Golden = { every: number, multiplier: number }

export type Options = {
	-- Conveyor length in studs. Items arrive at its end.
	length: number,
	-- Steps per second.
	rate: number,
	-- The step the sim starts at. A rebuild passes the old sim's tick.
	tick: number,
	-- Start steps of droppers that were already running, by ID, from `FactorySim.starts` of the previous sim.
	starts: { [string]: number }?,
	-- Golden items, from `Config.Economy.golden`; nil for none.
	golden: Golden?,
	-- Perk effects (ADR 0028), from `Perks.effects`: every item's value is multiplied by `income` and every dropper's
	-- interval by `dropperSpeed`. Nil means 1.
	income: number?,
	dropperSpeed: number?,
}

local FactorySim = {}

-- A prime just under 2^31 and the MINSTD multiplier: their product stays below 2^53, so the hash is exact in doubles
-- and gives the same answer on every machine.
local MODULUS = 2147483647 -- const: hash modulus, not a tuning value
local MULTIPLIER = 48271 -- const: hash multiplier, not a tuning value
local BLOCK_SPREAD = 7919 -- const: a prime that spreads run numbers apart before hashing, not a tuning value
local BYTE_SPREAD = 31 -- const: string hash base, not a tuning value

local function seedOf(id: string): number
	local seed = 1
	for index = 1, #id do
		seed = (seed * BYTE_SPREAD + string.byte(id, index)) % MODULUS
	end
	return seed
end

-- Which drop in run `block` of the dropper is golden: 0 to every - 1.
local function goldenSlot(seed: number, block: number, every: number): number
	local h = (seed + block * BLOCK_SPREAD) % (MODULUS - 1) + 1
	h = (h * MULTIPLIER) % MODULUS
	h = (h * MULTIPLIER) % MODULUS
	return h % every
end

local function isGolden(sim: Sim, dropper: Dropper, drop: number): boolean
	local every = sim.goldenEvery
	if every <= 0 then
		return false
	end
	return drop % every == goldenSlot(dropper.seed, drop // every, every)
end

-- How many of drops first..last (drop numbers, counted from step 0) are golden.
local function goldenCount(sim: Sim, dropper: Dropper, first: number, last: number): number
	local every = sim.goldenEvery
	if every <= 0 or last < first then
		return 0
	end
	local firstBlock, lastBlock = first // every, last // every
	if firstBlock == lastBlock then
		local slot = goldenSlot(dropper.seed, firstBlock, every)
		return if slot >= first % every and slot <= last % every then 1 else 0
	end
	local count = lastBlock - firstBlock - 1
	if goldenSlot(dropper.seed, firstBlock, every) >= first % every then
		count += 1
	end
	if goldenSlot(dropper.seed, lastBlock, every) <= last % every then
		count += 1
	end
	return count
end

local function byId(a: KindTypes.Def, b: KindTypes.Def): boolean
	return a.id < b.id
end

--[[
	Builds a sim from the machines one player owns on one line.
	@param defs the owned buildable definitions, in any order
	@param options line length, step rate, starting step and earlier start steps
	@return the sim
	@error when a definition names a kind with no file in `Logic/Kinds/`
]]
function FactorySim.new(defs: { KindTypes.Def }, options: Options): Sim
	local sorted = table.clone(defs)
	table.sort(sorted, byId)
	local build: KindTypes.LineBuild = {
		speed = 0,
		hasCollector = false,
		collectorMultiplier = 1,
		droppers = {},
		upgraders = {},
	}
	for _, def in sorted do
		local kind = (Kinds :: { [string]: KindTypes.Kind })[def.kind]
		assert(kind, `FactorySim: no kind file for "{def.kind}" (machine {def.id})`)
		kind.apply(build, def)
	end

	local running = build.speed > 0 and build.hasCollector
	local starts = options.starts or {}
	local golden = options.golden
	local goldenEvery = if golden and golden.every >= 1 then math.floor(golden.every) else 0
	local goldenBonus = if golden and goldenEvery > 0 then golden.multiplier - 1 else 0
	local droppers: { Dropper } = {}
	local incomeRate = 0
	local income = options.income or 1
	local dropperSpeed = options.dropperSpeed or 1
	for _, spec in build.droppers do
		local value = spec.itemValue * build.collectorMultiplier * income
		for _, upgrader in build.upgraders do
			if upgrader.at > spec.at then
				value *= upgrader.multiplier
			end
		end
		local intervalTicks = math.max(1, math.round(spec.interval * dropperSpeed * options.rate))
		local travelTicks = if running
			then math.max(1, math.ceil(math.max(0, options.length - spec.at) / build.speed * options.rate))
			else 0
		local startTick = if running then starts[spec.id] or options.tick else options.tick
		table.insert(droppers, {
			id = spec.id,
			at = spec.at,
			value = value,
			intervalTicks = intervalTicks,
			travelTicks = travelTicks,
			startTick = startTick,
			seed = seedOf(spec.id),
		})
		if running then
			local average = if goldenEvery > 0 then value * (1 + goldenBonus / goldenEvery) else value
			incomeRate += average * options.rate / intervalTicks
		end
	end

	return {
		rate = options.rate,
		length = options.length,
		tick = options.tick,
		running = running,
		speed = build.speed,
		droppers = droppers,
		incomeRate = incomeRate,
		skipCarry = 0,
		goldenEvery = goldenEvery,
		goldenBonus = goldenBonus,
	}
end

--[[
	Runs one fixed step.
	@param sim the sim
	@return the cash that arrived at the collector during this step; 0 when the line is not running
]]
function FactorySim.step(sim: Sim): number
	sim.tick += 1
	if not sim.running then
		return 0
	end
	local earned = 0
	for _, dropper in sim.droppers do
		local dropped = sim.tick - dropper.travelTicks
		if dropped >= dropper.startTick and dropped % dropper.intervalTicks == 0 then
			local golden = isGolden(sim, dropper, dropped // dropper.intervalTicks)
			earned += if golden then dropper.value * (1 + sim.goldenBonus) else dropper.value
		end
	end
	return earned
end

--[[
	Moves the sim past time the Scheduler could not step (beyond its catch-up cap), paying it by the income rate so a
	stall never costs cash (plan section 4.1).
	@param sim the sim
	@param seconds the skipped time, 0 or more
	@return the cash for the whole steps skipped; a fraction of a step is carried to the next call
]]
function FactorySim.skip(sim: Sim, seconds: number): number
	sim.skipCarry += math.max(0, seconds) * sim.rate
	local steps = math.floor(sim.skipCarry)
	sim.skipCarry -= steps
	sim.tick += steps
	return if sim.running then sim.incomeRate * steps / sim.rate else 0
end

--[[
	@param sim the sim
	@return cash per second while the line runs; 0 when it does not
]]
function FactorySim.incomeRate(sim: Sim): number
	return if sim.running then sim.incomeRate else 0
end

--[[
	The start step of every dropper on a running line, to pass to the next build or to the client.
	@param sim the sim
	@return start step by dropper ID; empty when the line is not running
]]
function FactorySim.starts(sim: Sim): { [string]: number }
	local starts: { [string]: number } = {}
	if sim.running then
		for _, dropper in sim.droppers do
			starts[dropper.id] = dropper.startTick
		end
	end
	return starts
end

--[[
	The cash that arrives after one step and up to and including another, without stepping. The client uses it to
	predict cash between server updates.
	@param sim the sim
	@param fromTick the step already counted (arrivals on it are not included); may have a fraction
	@param toTick the last step to count; may have a fraction
	@return the cash arriving on steps after `fromTick` up to `toTick`; 0 when the line is not running or toTick is not
	later
]]
function FactorySim.earnedBetween(sim: Sim, fromTick: number, toTick: number): number
	if not sim.running or toTick <= fromTick then
		return 0
	end
	local from = math.floor(fromTick)
	local to = math.floor(toTick)
	local earned = 0
	for _, dropper in sim.droppers do
		local interval = dropper.intervalTicks
		-- Drops that arrive in (from, to] were made in (from - travel, to - travel], and not before the start.
		local first = math.max(from - dropper.travelTicks + 1, dropper.startTick)
		local last = to - dropper.travelTicks
		if last >= first then
			local firstDrop = math.floor((first - 1) / interval) + 1
			local lastDrop = math.floor(last / interval)
			local count = math.max(0, lastDrop - firstDrop + 1)
			local golden = goldenCount(sim, dropper, firstDrop, lastDrop)
			earned += count * dropper.value + golden * dropper.value * sim.goldenBonus
		end
	end
	return earned
end

--[[
	Which droppers made an item between two moments, for sounds and effects. Visual only.
	@param sim the sim
	@param fromTick the earlier moment, in steps; items made at it are not counted
	@param toTick the later moment, in steps; items made at it are counted
	@param out filled from index 1 with the index in `sim.droppers` of each dropper that made at least one item, each
	listed once, in dropper order; entries past the count are left as they were
	@return how many entries of `out` are filled; 0 when the sim is stopped or `toTick` is not after `fromTick`
]]
function FactorySim.droppedBetween(sim: Sim, fromTick: number, toTick: number, out: { number }): number
	if not sim.running or toTick <= fromTick then
		return 0
	end
	local from = math.floor(fromTick)
	local to = math.floor(toTick)
	local count = 0
	for index, dropper in sim.droppers do
		-- Item k is made at step k * interval, from the dropper's start step on.
		local interval = dropper.intervalTicks
		local first = math.max(from + 1, dropper.startTick)
		if to >= first and math.floor(to / interval) > math.floor((first - 1) / interval) then
			count += 1
			out[count] = index
		end
	end
	return count
end

--[[
	Where every item on the belt is at a moment between steps, for drawing them. Visual only.
	@param sim the sim
	@param tick the moment, in steps, which may have a fraction
	@param out filled from index 1 with each item's distance along the conveyor, in studs; entries past the count are
	left as they were, so one table can be reused every frame
	@param maxPerDropper most items to report for one dropper, newest first
	@param golden when given, filled the same way with whether each item is golden
	@param sources when given, filled the same way with the index in `sim.droppers` of the dropper that made each item,
	so its look can follow its ore (ADR 0027)
	@param every when above 1, only items whose drop number is a multiple of it are reported (and `maxPerDropper`
	counts only those), so a thinned belt keeps showing the same items as they ride (ADR 0035); default 1
	@return how many entries of `out` are filled
]]
function FactorySim.itemsAt(
	sim: Sim,
	tick: number,
	out: { number },
	maxPerDropper: number,
	golden: { boolean }?,
	sources: { number }?,
	every: number?
): number
	if not sim.running then
		return 0
	end
	local stride = every or 1
	local count = 0
	local secondsPerTick = 1 / sim.rate
	for index, dropper in sim.droppers do
		local interval = dropper.intervalTicks
		local dropped = math.floor(tick / interval) * interval
		local shown = 0
		while shown < maxPerDropper and dropped >= dropper.startTick do
			local age = tick - dropped
			if age >= dropper.travelTicks then
				break
			end
			local number = dropped // interval
			if number % stride == 0 then
				count += 1
				shown += 1
				out[count] = math.min(sim.length, dropper.at + age * secondsPerTick * sim.speed)
				if golden then
					golden[count] = isGolden(sim, dropper, number)
				end
				if sources then
					sources[count] = index
				end
			end
			dropped -= interval
		end
	end
	return count
end

--[[
	How many items `itemsAt` would report at a moment with no thinning, worked out without listing them. The client
	uses it to choose how far to thin visited plots before drawing (ADR 0035). Visual only.
	@param sim the sim
	@param tick the moment, in steps, which may have a fraction
	@param maxPerDropper most items to count for one dropper
	@return the count; 0 when the line is not running
]]
function FactorySim.countAt(sim: Sim, tick: number, maxPerDropper: number): number
	if not sim.running then
		return 0
	end
	local count = 0
	for _, dropper in sim.droppers do
		local interval = dropper.intervalTicks
		-- Drop k (at step k * interval) is on the belt when it was made at or after the start, not after `tick`, and
		-- is younger than the travel time.
		local newest = math.floor(tick / interval)
		local oldest =
			math.max(math.ceil(dropper.startTick / interval), math.floor((tick - dropper.travelTicks) / interval) + 1)
		if newest >= oldest then
			count += math.min(maxPerDropper, newest - oldest + 1)
		end
	end
	return count
end

return FactorySim
