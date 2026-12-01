--!strict
-- Specs for Perks: what owned perks add up to, what the shop sells next, the order of the reasons a purchase is
-- refused, and the cross-file checks on perk config.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local Perks = require("../../../src/shared/Logic/Perks")

local perks: any = {
	Income = { id = "Income", order = 1, effect = "income", values = { 1.5, 2 }, costs = { 10, 25 } },
	Speed = { id = "Speed", order = 2, effect = "dropperSpeed", values = { 0.9 }, costs = { 15 } },
	Start = { id = "Start", order = 3, effect = "startCash", values = { 1000, 25000 }, costs = { 10, 40 } },
	Cheap = {
		id = "Cheap",
		order = 4,
		effect = "discount",
		values = { 0.9 },
		costs = { 30 },
		requires = { perk = "Income", level = 2 },
	},
	Boost = { id = "Boost", order = 0, effect = "points", values = { 1.1 }, costs = { 50 } },
}

describe("Perks", function()
	it("has no effect without perks", function()
		expect(Perks.effects({}, perks)).toEqual({
			income = 1,
			dropperSpeed = 1,
			startCash = 0,
			discount = 1,
			points = 1,
		})
	end)

	it("uses each owned perk's value at its level, and ignores unknown perks", function()
		local effects = Perks.effects({ Income = 2, Speed = 1, Start = 1, Cheap = 1, Boost = 1, Gone = 3 }, perks)
		expect(effects).toEqual({ income = 2, dropperSpeed = 0.9, startCash = 1000, discount = 0.9, points = 1.1 })
	end)

	it("counts a saved level above the top as the top", function()
		expect(Perks.effects({ Income = 9 }, perks).income).toBe(2)
	end)

	it("offers the next level and its cost, and nothing at the top", function()
		expect(Perks.offer("Income", {}, perks)).toEqual({ id = "Income", level = 1, cost = 10 })
		expect(Perks.offer("Income", { Income = 1 }, perks)).toEqual({ id = "Income", level = 2, cost = 25 })
		expect(Perks.offer("Income", { Income = 2 }, perks)).toBeNil()
		expect(Perks.offer("Nope", {}, perks)).toBeNil()
	end)

	it("refuses in order: unknown, top level, locked, then too few points", function()
		expect(Perks.check("Nope", {}, 1000, perks)).toBe("unknown")
		expect(Perks.check("Speed", { Speed = 1 }, 1000, perks)).toBe("maxLevel")
		expect(Perks.check("Cheap", { Income = 1 }, 1000, perks)).toBe("locked")
		expect(Perks.check("Cheap", { Income = 2 }, 29, perks)).toBe("notEnoughPoints")
		expect(Perks.check("Cheap", { Income = 2 }, 30, perks)).toBeNil()
	end)

	it("shows each level's value as a player reads it", function()
		expect(Perks.shown(perks.Income, 2)).toBe(2)
		expect(Perks.shown(perks.Speed, 1)).toBe(10)
		expect(Perks.shown(perks.Start, 2)).toBe(25000)
		expect(Perks.shown(perks.Cheap, 1)).toBe(10)
		expect(Perks.shown(perks.Boost, 1)).toBe(10)
	end)

	it("lists the shop by order, then by ID", function()
		expect(Perks.shopOrder(perks)).toEqual({ "Boost", "Income", "Speed", "Start", "Cheap" })
	end)

	it("reports perks whose costs, requirement or names do not add up", function()
		local broken: any = {
			Odd = { id = "Odd", order = 1, effect = "income", values = { 1.5, 2 }, costs = { 10 } },
			Lost = {
				id = "Lost",
				order = 2,
				effect = "income",
				values = { 1.5 },
				costs = { 10 },
				requires = {
					perk = "Nope",
					level = 1,
				},
			},
			High = {
				id = "High",
				order = 3,
				effect = "income",
				values = { 1.5 },
				costs = { 10 },
				requires = {
					perk = "Odd",
					level = 5,
				},
			},
		}
		local names = { odd = "Odd", oddInfo = "x", lost = "Lost", lostInfo = "x", high = "High" }
		expect(Perks.problems(broken, names)).toEqual({
			"Perks.High.requires: Odd has only 2 levels",
			"Strings.Perks.highInfo: missing; every perk says what it does",
			'Perks.Lost.requires: "Nope" is not a perk',
			"Perks.Odd.costs: has 1 entries, needs one per value (2)",
		})
	end)

	it("finds nothing wrong with the real perks", function()
		expect(Perks.problems(Config.Perks, Config.Strings.Perks)).toEqual({})
	end)
end)
