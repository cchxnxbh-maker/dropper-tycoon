--!strict
-- Specs for Leaderboard: highest income first, then fastest climb, then name; and what counts as a better climb.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Leaderboard = require("../../../src/shared/Logic/Leaderboard")

describe("Leaderboard", function()
	it("ranks by income, then climb time, then name, and keeps only the rows asked for", function()
		local rows = Leaderboard.rank({
			{ name = "Cy", income = 10, best = 0 },
			{ name = "Ada", income = 50, best = 0 },
			{ name = "Bo", income = 10, best = 40 },
			{ name = "Al", income = 10, best = 0 },
		}, 3)
		expect({ rows[1].name, rows[2].name, rows[3].name }).toEqual({ "Ada", "Bo", "Al" })
	end)

	it("counts only a faster climb as better, and any climb beats none", function()
		expect(Leaderboard.isBetter(40, 0)).toBe(true)
		expect(Leaderboard.isBetter(40, 45)).toBe(true)
		expect(Leaderboard.isBetter(46, 45)).toBe(false)
		expect(Leaderboard.isBetter(0, 0)).toBe(false)
	end)
end)
