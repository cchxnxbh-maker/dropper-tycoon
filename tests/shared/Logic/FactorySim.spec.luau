--!strict
-- Specs for FactorySim: items arrive when the formula says, upgraders and the collector multiply, the income rate is
-- the exact average of what steps pay, a rebuild keeps items on the belt, skipped time is paid by formula, results do
-- not depend on the order machines are listed, and the drawn items sit where the cash says they are.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local FactorySim = require("../../../src/shared/Logic/FactorySim")

local RATE = 10
local LENGTH = 90

local conveyor = { id = "Belt", kind = "Conveyor", params = { speed = 9 } }
local collector = { id = "Bin", kind = "Collector", params = { multiplier = 1 } }
-- Drops every 2 seconds (20 steps) at 0 studs; travels 90 studs at 9 a second, so 100 steps.
local coal = { id = "Coal", kind = "Dropper", params = { itemValue = 2, interval = 2, at = 0 } }
local washer = { id = "Washer", kind = "Upgrader", params = { multiplier = 1.5, at = 45 } }

local function options(tick: number?, starts: { [string]: number }?): FactorySim.Options
	return { length = LENGTH, rate = RATE, tick = tick or 0, starts = starts }
end

local function run(sim: FactorySim.Sim, steps: number): { number }
	local paid = {}
	for _ = 1, steps do
		local earned = FactorySim.step(sim)
		if earned > 0 then
			table.insert(paid, sim.tick)
		end
	end
	return paid
end

describe("FactorySim", function()
	it("pays nothing without a conveyor or without a collector", function()
		local noBelt = FactorySim.new({ collector, coal }, options())
		local noBin = FactorySim.new({ conveyor, coal }, options())
		expect(#run(noBelt, 300)).toBe(0)
		expect(#run(noBin, 300)).toBe(0)
		expect(FactorySim.incomeRate(noBin)).toBe(0)
	end)

	it("pays each item when it reaches the collector, one interval apart", function()
		local sim = FactorySim.new({ conveyor, collector, coal }, options())
		-- Dropped at step 0, 20, 40...; each travels 100 steps.
		expect(run(sim, 160)).toEqual({ 100, 120, 140, 160 })
	end)

	it("multiplies only items dropped before an upgrader, and by the collector", function()
		local late = { id = "Late", kind = "Dropper", params = { itemValue = 10, interval = 2, at = 60 } }
		local bin = { id = "Bin", kind = "Collector", params = { multiplier = 2 } }
		local sim = FactorySim.new({ conveyor, bin, coal, late, washer }, options())
		local byId = {}
		for _, dropper in sim.droppers do
			byId[dropper.id] = dropper.value
		end
		expect(byId.Coal).toBe(2 * 1.5 * 2)
		expect(byId.Late).toBe(10 * 2)
	end)

	it("multiplies item values and shortens intervals by the perk effects", function()
		local opts = options()
		opts.income = 3
		opts.dropperSpeed = 0.5
		local sim = FactorySim.new({ conveyor, collector, coal }, opts)
		expect(sim.droppers[1].value).toBe(2 * 3)
		expect(sim.droppers[1].intervalTicks).toBe(10)
		expect(FactorySim.incomeRate(sim)).toBeCloseTo(6, 1e-9)
		-- Dropped at step 0, 10, 20...; each still travels 100 steps.
		expect(run(sim, 130)).toEqual({ 100, 110, 120, 130 })
	end)

	it("has an income rate equal to what the steps pay on average", function()
		local copper = { id = "Copper", kind = "Dropper", params = { itemValue = 5, interval = 2.5, at = 30 } }
		local sim = FactorySim.new({ conveyor, collector, coal, copper, washer }, options())
		local total = 0
		for _ = 1, 100 do
			FactorySim.step(sim)
		end
		-- After the belt fills, 100 seconds (a whole number of both intervals) pay exactly rate times 100.
		for _ = 1, 1000 do
			total += FactorySim.step(sim)
		end
		expect(total).toBeCloseTo(FactorySim.incomeRate(sim) * 100, 1e-9)
		expect(FactorySim.incomeRate(sim)).toBeCloseTo(2 * 1.5 / 2 + 5 * 1.5 / 2.5, 1e-9)
	end)

	it("gives the same results whatever order the machines are listed in", function()
		local a = FactorySim.new({ conveyor, collector, coal, washer }, options())
		local b = FactorySim.new({ washer, coal, collector, conveyor }, options())
		expect(run(a, 400)).toEqual(run(b, 400))
		expect(FactorySim.incomeRate(a)).toBe(FactorySim.incomeRate(b))
	end)

	it("starts a new dropper from the step it joined, and keeps the earlier ones after a rebuild", function()
		local first = FactorySim.new({ conveyor, collector, coal }, options())
		run(first, 50)
		-- Items dropped at 0, 20 and 40 are on the belt. A new dropper joins at step 50.
		local copper = { id = "Copper", kind = "Dropper", params = { itemValue = 5, interval = 2, at = 0 } }
		local rebuilt =
			FactorySim.new({ conveyor, collector, coal, copper }, options(first.tick, FactorySim.starts(first)))
		expect(FactorySim.starts(rebuilt)).toEqual({ Coal = 0, Copper = 50 })
		local coalPaid, copperPaid = 0, 0
		for _ = 1, 110 do
			FactorySim.step(rebuilt)
			local dropped = rebuilt.tick - rebuilt.droppers[1].travelTicks
			if dropped >= 0 and dropped % 20 == 0 then
				coalPaid += 1
			end
			if dropped >= 50 and dropped % 20 == 0 then
				copperPaid += 1
			end
		end
		-- Coal's items from steps 0, 20, 40 and 60 arrive by step 160; Copper's first drop is at step 60.
		expect(coalPaid).toBe(4)
		expect(copperPaid).toBe(1)
	end)

	it("forgets start steps when the line stops, and starts afresh when it runs again", function()
		local stopped = FactorySim.new({ conveyor, coal }, options(30))
		expect(FactorySim.starts(stopped)).toEqual({})
		local running = FactorySim.new({ conveyor, collector, coal }, options(30, FactorySim.starts(stopped)))
		expect(FactorySim.starts(running)).toEqual({ Coal = 30 })
		-- The first drop at or after step 30 on a 20-step interval is step 40; it arrives at 140.
		expect(run(running, 120)[1]).toBe(140)
	end)

	it("pays skipped time by the income rate and carries fractions of a step", function()
		local sim = FactorySim.new({ conveyor, collector, coal }, options())
		expect(FactorySim.skip(sim, 0.25)).toBeCloseTo(FactorySim.incomeRate(sim) * 0.2, 1e-9)
		expect(sim.tick).toBe(2)
		-- The 0.05 seconds left over joins the next skip: 0.3 seconds is three whole steps.
		expect(FactorySim.skip(sim, 0.25)).toBeCloseTo(FactorySim.incomeRate(sim) * 0.3, 1e-9)
		expect(sim.tick).toBe(5)
		local stopped = FactorySim.new({ coal }, options())
		expect(FactorySim.skip(stopped, 10)).toBe(0)
	end)

	it("draws items between the dropper and the collector, matching the steps that pay", function()
		local sim = FactorySim.new({ conveyor, collector, coal }, options())
		local out = {}
		-- At step 50, items dropped at 0, 20 and 40 are 45, 27 and 9 studs along.
		expect(FactorySim.itemsAt(sim, 50, out, 40)).toBe(3)
		expect(out[1]).toBeCloseTo(9, 1e-9)
		expect(out[2]).toBeCloseTo(27, 1e-9)
		expect(out[3]).toBeCloseTo(45, 1e-9)
		-- At step 100 the first item arrives and is paid, so it is no longer drawn; a new one has just dropped.
		expect(FactorySim.itemsAt(sim, 100, out, 40)).toBe(5)
		expect(out[1]).toBeCloseTo(0, 1e-9)
		expect(out[5]).toBeCloseTo(72, 1e-9)
		expect(FactorySim.itemsAt(sim, 50, out, 2)).toBe(2)
	end)

	it("says which dropper made each item drawn, so its look can follow its ore", function()
		local late = { id = "Late", kind = "Dropper", params = { itemValue = 1, interval = 2, at = 30 } }
		local sim = FactorySim.new({ conveyor, collector, coal, late }, options())
		local out, sources = {}, {}
		local count = FactorySim.itemsAt(sim, 50, out, 40, nil, sources)
		expect(count > 3).toBe(true)
		for index = 1, count do
			local dropper = sim.droppers[sources[index]]
			-- Every item is on the belt at or past the dropper that made it.
			expect(out[index] >= dropper.at).toBe(true)
		end
		local seen: { [string]: boolean } = {}
		for index = 1, count do
			seen[sim.droppers[sources[index]].id] = true
		end
		expect(seen).toEqual({ Coal = true, Late = true })
	end)

	it("draws nothing before a dropper's start or on a stopped line", function()
		local sim = FactorySim.new({ conveyor, collector, coal }, options(35))
		local out = {}
		expect(FactorySim.itemsAt(sim, 39, out, 40)).toBe(0)
		expect(FactorySim.itemsAt(sim, 41, out, 40)).toBe(1)
		local stopped = FactorySim.new({ conveyor, coal }, options())
		expect(FactorySim.itemsAt(stopped, 50, out, 40)).toBe(0)
	end)

	it("counts the cash between two steps exactly as stepping would", function()
		local copper = { id = "Copper", kind = "Dropper", params = { itemValue = 5, interval = 2.5, at = 30 } }
		local sim = FactorySim.new({ conveyor, collector, coal, copper, washer }, options(7, { Coal = 0 }))
		local stepped = FactorySim.new({ conveyor, collector, coal, copper, washer }, options(7, { Coal = 0 }))
		local total = 0
		for _ = 1, 400 do
			total += FactorySim.step(stepped)
			expect(FactorySim.earnedBetween(sim, 7, stepped.tick)).toBeCloseTo(total, 1e-9)
		end
		-- Fractions of a step count only whole steps passed, and an empty or backwards range is nothing.
		expect(FactorySim.earnedBetween(sim, 99.5, 100.2)).toBe(FactorySim.earnedBetween(sim, 99, 100))
		expect(FactorySim.earnedBetween(sim, 200, 200)).toBe(0)
		expect(FactorySim.earnedBetween(sim, 300, 200)).toBe(0)
		expect(FactorySim.earnedBetween(FactorySim.new({ coal }, options()), 0, 1000)).toBe(0)
	end)

	it("lists each dropper that made an item in a range once, from its start step on", function()
		local copper = { id = "Copper", kind = "Dropper", params = { itemValue = 5, interval = 3, at = 30 } }
		local sim = FactorySim.new({ conveyor, collector, coal, copper }, options(0, { Coal = 0, Copper = 35 }))
		local out: { number } = {}
		local index: { [string]: number } = {}
		for at, dropper in sim.droppers do
			index[dropper.id] = at
		end
		-- Coal drops at steps 20, 40, 60...; Copper every 30 steps from step 35, so at 60, 90...
		expect(FactorySim.droppedBetween(sim, 15, 25, out)).toBe(1)
		expect(out[1]).toBe(index.Coal)
		expect(FactorySim.droppedBetween(sim, 20, 39, out)).toBe(0)
		expect(FactorySim.droppedBetween(sim, 30, 59, out)).toBe(1)
		expect(out[1]).toBe(index.Coal)
		local count = FactorySim.droppedBetween(sim, 59.5, 60.2, out)
		expect(count).toBe(2)
		-- A long range lists each dropper once.
		expect(FactorySim.droppedBetween(sim, 0, 1000, out)).toBe(2)
		expect(FactorySim.droppedBetween(sim, 100, 100, out)).toBe(0)
		expect(FactorySim.droppedBetween(sim, 200, 100, out)).toBe(0)
		expect(FactorySim.droppedBetween(FactorySim.new({ coal }, options()), 0, 1000, out)).toBe(0)
	end)

	it("predicts cash that never goes down when each sync says the step its cash counts up to", function()
		-- Repro for the counter jumping back (ADR 0031). The server's steps lag the clock unevenly (the Scheduler
		-- catches up in bursts), so a step worked out from a sync's time is not the step its cash counts up to, and
		-- items were counted twice until the next sync took them back. Predicting from the synced step only climbs.
		local copper = { id = "Copper", kind = "Dropper", params = { itemValue = 5, interval = 0.3, at = 30 } }
		local machines: { any } = { conveyor, collector, coal, copper, washer }
		local function predictions(fromClock: boolean): { number }
			local server = FactorySim.new(machines, options(0, nil))
			local client = FactorySim.new(machines, options(0, nil))
			local cash, syncedCash, syncedFrom = 0, 0, 0
			local shown: { number } = {}
			for clock = 1, 600 do
				-- One step a clock tick, but every fourth tick runs two and the next runs none.
				local steps = if clock % 4 == 0 then 2 elseif clock % 4 == 1 and clock > 1 then 0 else 1
				for _ = 1, steps do
					cash += FactorySim.step(server)
				end
				if clock % 3 == 0 then
					syncedCash, syncedFrom = cash, if fromClock then clock else server.tick
				end
				table.insert(shown, syncedCash + FactorySim.earnedBetween(client, syncedFrom, clock + 0.5))
			end
			return shown
		end
		local function climbs(shown: { number }): boolean
			for index = 2, #shown do
				if shown[index] < shown[index - 1] then
					return false
				end
			end
			return true
		end
		expect(climbs(predictions(false))).toBe(true)
		-- The old way, from the sync's time, goes down: this is the bug.
		expect(climbs(predictions(true))).toBe(false)
	end)

	it("makes exactly one golden item in each run, worth the multiplier, and keeps every count exact", function()
		local golden = { every = 5, multiplier = 10 }
		local function goldenOptions(tick: number?): FactorySim.Options
			return { length = LENGTH, rate = RATE, tick = tick or 0, starts = nil, golden = golden }
		end
		local copper = { id = "Copper", kind = "Dropper", params = { itemValue = 5, interval = 2.5, at = 30 } }
		local sim = FactorySim.new({ conveyor, collector, coal, copper }, goldenOptions())
		local stepped = FactorySim.new({ conveyor, collector, coal, copper }, goldenOptions())
		-- Coal drops every 20 steps and Copper every 25. Each run of 5 pays 4 plain items and 1 worth 10 of them.
		local coalItems, coalGolden, total = 0, 0, 0
		for _ = 1, 1000 do
			local earned = FactorySim.step(stepped)
			total += earned
			expect(FactorySim.earnedBetween(sim, 0, stepped.tick)).toBeCloseTo(total, 1e-9)
		end
		-- Over a long stretch the pay matches the income rate, give or take a golden item at each end per dropper.
		local before = total
		for _ = 1, 10000 do
			total += FactorySim.step(stepped)
		end
		expect(total - before).toBeCloseTo(FactorySim.incomeRate(sim) * 1000, 2 * (2 * 9 + 5 * 9))
		expect(FactorySim.incomeRate(sim)).toBeCloseTo((2 / 2 + 5 / 2.5) * (1 + 9 / 5), 1e-9)
		-- Coal alone: drops 0 to 24 arrive by step 580, 5 whole runs, so 5 of them are golden.
		local alone = FactorySim.new({ conveyor, collector, coal }, goldenOptions())
		for _ = 1, 580 do
			local earned = FactorySim.step(alone)
			if earned > 0 then
				coalItems += 1
				if earned == 20 then
					coalGolden += 1
				else
					expect(earned).toBe(2)
				end
			end
		end
		expect(coalItems).toBe(25)
		expect(coalGolden).toBe(5)
		-- The drawn items say which are golden, and agree with what arrives.
		local out, flags = {}, {}
		local count = FactorySim.itemsAt(alone, 580, out, 40, flags)
		expect(count).toBe(5)
		local shown = 0
		for index = 1, count do
			if flags[index] then
				shown += 1
			end
		end
		expect(shown <= 2).toBe(true)
		-- Without golden items nothing changes.
		expect(FactorySim.incomeRate(FactorySim.new({ conveyor, collector, coal }, options()))).toBe(1)
	end)

	it("rejects a machine whose kind has no file", function()
		expect(function()
			FactorySim.new({ { id = "Odd", kind = "Furnace", params = {} } }, options())
		end).toThrow("no kind file")
	end)
end)

-- Every whole step and every half step from 0 to 600, so the counts are checked between steps too.
local function moments(): { number }
	local list: { number } = {}
	for tick = 0, 600 do
		table.insert(list, tick)
		table.insert(list, tick + 0.5)
	end
	return list
end

describe("FactorySim.countAt", function()
	local copper = { id = "Copper", kind = "Dropper", params = { itemValue = 5, interval = 2.5, at = 30 } }

	it("counts the same items itemsAt lists, at every moment, with a large or a small cap per dropper", function()
		local sim = FactorySim.new({ conveyor, collector, coal, copper, washer }, options())
		local out: { number } = {}
		for _, tick in moments() do
			expect(FactorySim.countAt(sim, tick, 1000)).toBe(FactorySim.itemsAt(sim, tick, out, 1000))
			expect(FactorySim.countAt(sim, tick, 3)).toBe(FactorySim.itemsAt(sim, tick, out, 3))
		end
	end)

	it("is zero on a line that is not running", function()
		local noBelt = FactorySim.new({ collector, coal, copper }, options())
		local noBin = FactorySim.new({ conveyor, coal, copper }, options())
		local onlyCoal = FactorySim.new({ coal }, options())
		for _, tick in moments() do
			expect(FactorySim.countAt(noBelt, tick, 1000)).toBe(0)
			expect(FactorySim.countAt(noBin, tick, 1000)).toBe(0)
			expect(FactorySim.countAt(onlyCoal, tick, 3)).toBe(0)
		end
	end)

	it("counts a dropper from the step it joined, and not before", function()
		local joined = FactorySim.new({ conveyor, collector, coal, copper }, options(0, { Copper = 50 }))
		local coalOnly = FactorySim.new({ conveyor, collector, coal }, options(0, { Coal = 0 }))
		local out: { number } = {}
		for _, tick in moments() do
			expect(FactorySim.countAt(joined, tick, 1000)).toBe(FactorySim.itemsAt(joined, tick, out, 1000))
			if tick < 50 then
				-- Before Copper joins, the line counts exactly what it counts without Copper.
				expect(FactorySim.countAt(joined, tick, 1000)).toBe(FactorySim.countAt(coalOnly, tick, 1000))
			end
		end
		-- Copper's first drop is at step 50 and is on the belt straight away.
		expect(FactorySim.countAt(joined, 50, 1000)).toBe(FactorySim.countAt(coalOnly, 50, 1000) + 1)
	end)

	it("lists nothing more under every = 2 than under every = 1, and about half as many", function()
		local sim = FactorySim.new({ conveyor, collector, coal, copper, washer }, options())
		local all: { number } = {}
		local half: { number } = {}
		for _, tick in moments() do
			local count1 = FactorySim.itemsAt(sim, tick, all, 1000)
			local count2 = FactorySim.itemsAt(sim, tick, half, 1000, nil, nil, 2)
			expect(count2 <= count1).toBe(true)
			expect(count2 >= math.floor(count1 / 2) - #sim.droppers).toBe(true)
			-- Every position reported under every = 2 is one of the positions reported under every = 1.
			local seen: { [number]: boolean } = {}
			for index = 1, count1 do
				seen[all[index]] = true
			end
			for index = 1, count2 do
				expect(seen[half[index]]).toBe(true)
			end
		end
	end)

	it("gives the same output for every = 1 as when every is left out", function()
		local sim = FactorySim.new({ conveyor, collector, coal, copper, washer }, options())
		local plain: { number } = {}
		local explicit: { number } = {}
		local plainGolden, explicitGolden: { boolean } = {}, {}
		local plainSources, explicitSources: { number } = {}, {}
		for _, tick in moments() do
			local countPlain = FactorySim.itemsAt(sim, tick, plain, 1000, plainGolden, plainSources)
			local countExplicit = FactorySim.itemsAt(sim, tick, explicit, 1000, explicitGolden, explicitSources, 1)
			expect(countExplicit).toBe(countPlain)
			for index = 1, countPlain do
				expect(explicit[index]).toBe(plain[index])
				expect(explicitGolden[index]).toBe(plainGolden[index])
				expect(explicitSources[index]).toBe(plainSources[index])
			end
		end
	end)
end)
