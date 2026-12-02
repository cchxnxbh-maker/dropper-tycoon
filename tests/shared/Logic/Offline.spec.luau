--!strict
-- Specs for Offline: the away time, the cap and the rate with and without perks, nothing for short or unknown
-- absences, the income rate from a saved factory, and how a duration splits for the screen.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local FactoryLayout = require("../../../src/shared/Logic/FactoryLayout")
local FactorySim = require("../../../src/shared/Logic/FactorySim")
local Levels = require("../../../src/shared/Logic/Levels")
local Offline = require("../../../src/shared/Logic/Offline")
local Perks = require("../../../src/shared/Logic/Perks")

local rules: any = { capHours = 2, rate = 0.5, minSeconds = 60, stampSeconds = 30, devAwaySeconds = 10800 }
local none = Perks.effects({}, {})
local HOUR = 3600

local function withOffline(cap: number, rate: number): Perks.Effects
	local effects = table.clone(none)
	effects.offlineCap = cap
	effects.offlineRate = rate
	return effects
end

describe("Offline", function()
	it("measures the away time, and treats a never-seen player or a clock that went back as no time", function()
		expect(Offline.away(1000, 4600)).toBe(3600)
		expect(Offline.away(0, 4600)).toBe(0)
		expect(Offline.away(5000, 4600)).toBe(0)
	end)

	it("pays half the income for the time away", function()
		local payout = Offline.payout(HOUR, 10, rules, none)
		expect(payout.amount).toBe(18000)
		expect(payout.paidSeconds).toBe(HOUR)
		expect(payout.away).toBe(HOUR)
		expect(payout.capSeconds).toBe(2 * HOUR)
		expect(payout.share).toBe(0.5)
	end)

	it("stops paying at the cap", function()
		local payout = Offline.payout(10 * HOUR, 10, rules, none)
		expect(payout.paidSeconds).toBe(2 * HOUR)
		expect(payout.amount).toBe(36000)
		expect(payout.away).toBe(10 * HOUR)
	end)

	it("lets the perks raise the cap and the rate", function()
		local payout = Offline.payout(10 * HOUR, 10, rules, withOffline(4, 1.6))
		expect(payout.capSeconds).toBe(8 * HOUR)
		expect(payout.share).toBe(0.8)
		expect(payout.amount).toBe(math.floor(10 * 8 * HOUR * 0.8))
	end)

	it("never pays more than the full income rate", function()
		local _, share = Offline.limits(rules, withOffline(1, 5))
		expect(share).toBe(1)
	end)

	it("pays nothing for a short absence or a factory that makes nothing", function()
		expect(Offline.payout(59, 10, rules, none).amount).toBe(0)
		expect(Offline.payout(60, 10, rules, none).amount).toBe(300)
		expect(Offline.payout(HOUR, 0, rules, none).amount).toBe(0)
	end)

	it("pays whole cash", function()
		expect(Offline.payout(61, 0.3, rules, none).amount).toBe(9)
	end)

	it("works out the saved factory's income rate as the server's sim does", function()
		local owned = { StarterConveyor = true, BasicCollector = true, CoalDropper = true, CopperDropper = true }
		local levels = { CoalDropper = 3 }
		local effects = Perks.effects({ IncomeBoost = 1 }, Config.Perks)
		local ids = { "BasicCollector", "CoalDropper", "CopperDropper", "StarterConveyor" }
		local sim = FactorySim.new(Levels.defs(Config.Buildables, ids, levels) :: { any }, {
			length = FactoryLayout.length(Config.Factory),
			rate = Config.Tuning.Timing.simRate,
			tick = 0,
			golden = Config.Economy.golden,
			income = effects.income,
			dropperSpeed = effects.dropperSpeed,
		})
		local rate = Offline.incomeRate({ owned = owned, levels = levels }, effects, Config)
		expect(rate > 0).toBe(true)
		expect(rate).toBe(FactorySim.incomeRate(sim))
	end)

	it("gives no income for a factory with no collector, or none at all", function()
		expect(
			Offline.incomeRate({ owned = { StarterConveyor = true, CoalDropper = true }, levels = {} }, none, Config)
		).toBe(0)
		expect(Offline.incomeRate({ owned = {}, levels = {} }, none, Config)).toBe(0)
	end)

	it("splits a duration into hours and minutes", function()
		local hours, minutes = Offline.clock(3 * HOUR + 12 * 60 + 59)
		expect(hours).toBe(3)
		expect(minutes).toBe(12)
		hours, minutes = Offline.clock(45 * 60)
		expect(hours).toBe(0)
		expect(minutes).toBe(45)
	end)
end)
