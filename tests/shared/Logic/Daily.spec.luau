--!strict
-- Specs for Daily: a streak grows on consecutive days, resets after a missed one, pays once a day, and pays the last
-- reward for a long streak.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Daily = require("../../../src/shared/Logic/Daily")

local function pair(due: boolean, streak: number): { due: boolean, streak: number }
	return { due = due, streak = streak }
end

local rewards = {
	{ worthSeconds = 60, minCash = 100 },
	{ worthSeconds = 120, minCash = 200 },
}

describe("Daily", function()
	it("counts whole UTC days", function()
		expect(Daily.dayOf(0)).toBe(0)
		expect(Daily.dayOf(86399)).toBe(0)
		expect(Daily.dayOf(86400 * 3 + 5)).toBe(3)
	end)

	it("starts at day 1, adds a day each day in a row, and starts again after a missed day", function()
		expect(pair(Daily.next(0, 0, 100))).toEqual({ due = true, streak = 1 })
		expect(pair(Daily.next(99, 4, 100))).toEqual({ due = true, streak = 5 })
		expect(pair(Daily.next(97, 4, 100))).toEqual({ due = true, streak = 1 })
	end)

	it("pays once a day", function()
		expect(pair(Daily.next(100, 3, 100))).toEqual({ due = false, streak = 3 })
	end)

	it("pays seconds of income with a floor, and the last reward for a long streak", function()
		expect(Daily.reward(1, rewards, 0)).toBe(100)
		expect(Daily.reward(1, rewards, 10)).toBe(600)
		expect(Daily.reward(9, rewards, 10)).toBe(1200)
		expect(Daily.reward(1, {}, 10)).toBe(0)
	end)
end)
