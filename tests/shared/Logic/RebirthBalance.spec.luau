--!strict
-- Specs for RebirthBalance: the real config's first rebirth lands inside its target and every cycle unlocks, perks are
-- bought cheapest first, and broken targets are reported in plain words.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local RebirthBalance = require("../../../src/shared/Logic/RebirthBalance")

describe("RebirthBalance", function()
	it("keeps the real config inside the rebirth targets", function()
		local cycles = RebirthBalance.run(Config)
		expect(#cycles).toBe(Config.Economy.rebirth.cycles)
		expect(RebirthBalance.problems(cycles, Config.Economy)).toEqual({})
	end)

	it("pays points on the first rebirth and spends them on perks", function()
		local cycles = RebirthBalance.run(Config)
		expect(cycles[1].gain > 0).toBe(true)
		expect(#cycles[1].bought > 0).toBe(true)
	end)

	it("makes later cycles no slower than the first, thanks to the perks", function()
		local cycles = RebirthBalance.run(Config)
		expect(cycles[#cycles].seconds <= cycles[1].seconds).toBe(true)
	end)

	it("reports a first rebirth outside the target and a cycle that reaches the cap", function()
		local economy: any = table.clone(Config.Economy)
		economy.rebirth = table.clone(Config.Economy.rebirth)
		economy.rebirth.firstMinutes = { min = 1, max = 2 }
		local cycles: { RebirthBalance.Cycle } = {
			{ seconds = 600, unlocked = true, peakCash = 10, gain = 5, bought = {} },
			{ seconds = 300, unlocked = true, peakCash = economy.maxCash, gain = 5, bought = {} },
		}
		expect(RebirthBalance.problems(cycles, economy)).toEqual({
			"the first rebirth unlocks at 10.0 min, outside Economy.rebirth.firstMinutes (1 to 2)",
			"rebirth cycle 2 reached Economy.maxCash (ADR 0009)",
		})
	end)
end)
