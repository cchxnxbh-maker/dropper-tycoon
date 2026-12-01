--!strict
-- Specs for Prestige: when a rebirth unlocks, how many points it pays, and that short cycles never beat a long one.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Prestige = require("../../../src/shared/Logic/Prestige")

local rules: any = {
	unlockCash = 1000000,
	pointScale = 10,
	pointUnit = 1000000,
	firstMinutes = { min = 15, max = 20 },
	cycles = 3,
}

describe("Prestige", function()
	it("unlocks once the cycle has earned enough, with progress on a log scale", function()
		expect(Prestige.unlocked(999999, rules)).toBe(false)
		expect(Prestige.unlocked(1000000, rules)).toBe(true)
		expect(Prestige.progress(0, rules)).toBe(0)
		expect(Prestige.progress(999, rules)).toBeCloseTo(0.5, 1e-6)
		expect(Prestige.progress(5000000, rules)).toBe(1)
	end)

	it("pays floor(10 * sqrt(lifetime / 1M)) in all", function()
		expect(Prestige.totalPoints(0, rules)).toBe(0)
		expect(Prestige.totalPoints(1000000, rules)).toBe(10)
		expect(Prestige.totalPoints(4000000, rules)).toBe(20)
		expect(Prestige.totalPoints(3000000, rules)).toBe(17)
	end)

	it("pays only the difference from points already awarded, times the booster, rounded down", function()
		expect(Prestige.gain(4000000, 10, 1, rules)).toBe(10)
		expect(Prestige.gain(4000000, 10, 1.1, rules)).toBe(11)
		expect(Prestige.gain(4000000, 10, 1.25, rules)).toBe(12)
		expect(Prestige.gain(4000000, 25, 1, rules)).toBe(0)
	end)

	it("never pays more for many short cycles than for one long cycle that earns the same", function()
		local awarded, paid, lifetime = 0, 0, 0
		for _ = 1, 16 do
			lifetime += 1000000
			paid += Prestige.gain(lifetime, awarded, 1, rules)
			awarded = Prestige.totalPoints(lifetime, rules)
		end
		expect(paid <= Prestige.gain(lifetime, 0, 1, rules)).toBe(true)
	end)
end)
