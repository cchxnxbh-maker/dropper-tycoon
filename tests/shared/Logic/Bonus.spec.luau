--!strict
-- Specs for Bonus: what rewards pay, the boost meter, and where and when cash drops appear.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Bonus = require("../../../src/shared/Logic/Bonus")

describe("Bonus", function()
	it("pays some seconds of income, never less than the floor", function()
		expect(Bonus.worth(10, { worthSeconds = 20, minCash = 5 })).toBe(200)
		expect(Bonus.worth(0, { worthSeconds = 20, minCash = 5 })).toBe(5)
		expect(Bonus.worth(-3, { worthSeconds = 20, minCash = 5 })).toBe(5)
	end)

	it("fills the meter one click at a time and empties it when full", function()
		local boost = { clicks = 3 }
		local clicks, full = Bonus.click(0, boost)
		expect(clicks).toBe(1)
		expect(full).toBe(false)
		clicks, full = Bonus.click(clicks, boost)
		expect(clicks).toBe(2)
		expect(full).toBe(false)
		clicks, full = Bonus.click(clicks, boost)
		expect(clicks).toBe(0)
		expect(full).toBe(true)
	end)

	it("makes the boost meter wait out the boost and then its cooldown", function()
		expect(Bonus.boostReadyAt(100, { seconds = 30, cooldownSeconds = 90 })).toBe(220)
		expect(Bonus.boostReadyAt(100, { seconds = 30, cooldownSeconds = 0 })).toBe(130)
	end)

	it("works out how much an active player's bonuses add to income", function()
		local drops = { worthSeconds = 15, minSeconds = 45, maxSeconds = 75 }
		-- The boost runs a quarter of the time and drops pay 15 seconds a minute: a quarter each.
		expect(Bonus.activeIncome({ multiplier = 2, seconds = 30, cooldownSeconds = 90 }, drops)).toBeCloseTo(1.5, 1e-9)
		-- With no cooldown the boost runs all the time.
		expect(Bonus.activeIncome({ multiplier = 2, seconds = 30, cooldownSeconds = 0 }, drops)).toBeCloseTo(2.25, 1e-9)
	end)

	it("puts drops inside the plot, clear of the edges", function()
		local x, z = Bonus.dropSpot(0, 0, 160, 10)
		expect({ x, z }).toEqual({ -70, -70 })
		x, z = Bonus.dropSpot(0.5, 0.75, 160, 10)
		expect({ x, z }).toEqual({ 0, 35 })
	end)

	it("waits between the shortest and longest delay for the next drop", function()
		local drops = { minSeconds = 20, maxSeconds = 40 }
		expect(Bonus.dropDelay(0, drops)).toBe(20)
		expect(Bonus.dropDelay(0.5, drops)).toBe(30)
	end)

	it("makes the parkour reward wait its cooldown after a claim, and never before the first", function()
		expect(Bonus.parkourReadyAt(0, 900)).toBe(0)
		expect(Bonus.parkourReadyAt(1000, 900)).toBe(1900)
	end)
end)
