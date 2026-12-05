--!strict
-- Specs for Settings: the defaults pass the rule, copies drop stray fields, sliders snap and stay in range, the menu
-- size steps between the offered sizes, and a big panel grows only until it fits.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Settings = require("../../../src/shared/Logic/Settings")
local Validate = require("../../../src/shared/Logic/Validate")

local STEPS = { 80, 90, 100, 110, 120 }

describe("Settings", function()
	it("starts a new player at full volume, normal size and all effects, which the rule accepts", function()
		local fresh = Settings.defaults()
		expect(fresh).toEqual({
			master = 100,
			music = 100,
			sfx = 100,
			ui = 100,
			uiScale = 100,
			reducedEffects = false,
		})
		expect(#Validate.run(fresh, Settings.rule, "settings")).toBe(0)
	end)

	it("refuses stray fields, so a request cannot grow the save", function()
		local extra = Settings.defaults() :: any
		extra.cash = 1e9
		expect(#Validate.run(extra, Settings.rule, "settings")).toBe(1)
		expect(Settings.copy(extra)).toEqual(Settings.defaults())
	end)

	it("tells equal settings from different ones", function()
		local changed = Settings.defaults()
		expect(Settings.same(changed, Settings.defaults())).toBe(true)
		changed.reducedEffects = true
		expect(Settings.same(changed, Settings.defaults())).toBe(false)
	end)

	it("snaps a slider to the nearest step and keeps it from 0 to 100", function()
		expect(Settings.snapVolume(0.73, 5)).toBe(75)
		expect(Settings.snapVolume(0.72, 5)).toBe(70)
		expect(Settings.snapVolume(0, 5)).toBe(0)
		expect(Settings.snapVolume(1, 5)).toBe(100)
		expect(Settings.snapVolume(-0.4, 5)).toBe(0)
		expect(Settings.snapVolume(1.7, 5)).toBe(100)
	end)

	it("moves a volume one step with - and +, never past 0 or 100", function()
		expect(Settings.stepVolume(50, 5, 1)).toBe(55)
		expect(Settings.stepVolume(50, 5, -1)).toBe(45)
		expect(Settings.stepVolume(100, 5, 1)).toBe(100)
		expect(Settings.stepVolume(3, 5, -1)).toBe(0)
	end)

	it("steps the menu size between the offered sizes and stops at the ends", function()
		expect(Settings.stepScale(100, STEPS, 1)).toBe(110)
		expect(Settings.stepScale(100, STEPS, -1)).toBe(90)
		expect(Settings.stepScale(120, STEPS, 1)).toBe(120)
		expect(Settings.stepScale(80, STEPS, -1)).toBe(80)
	end)

	it("moves a saved size that is no longer offered from the nearest offered one", function()
		expect(Settings.stepScale(150, STEPS, 0)).toBe(120)
		expect(Settings.stepScale(104, STEPS, 1)).toBe(110)
		expect(Settings.stepScale(50, STEPS, 1)).toBe(90)
	end)

	it("grows small pieces by the whole setting and big panels only until they fit", function()
		expect(Settings.fit(1.2, 0.14, 0.07, 0.96)).toBe(1.2)
		-- A panel 0.9 of the screen tall may grow to 0.96 of it, not 1.08.
		expect(math.abs(Settings.fit(1.2, 0.56, 0.9, 0.96) - 0.96 / 0.9) < 1e-9).toBe(true)
		-- A panel already too big is never shrunk below normal by this.
		expect(Settings.fit(1.2, 0.5, 1, 0.96)).toBe(1)
		-- Smaller sizes always apply in full.
		expect(Settings.fit(0.8, 0.56, 0.9, 0.96)).toBe(0.8)
		expect(Settings.fit(1.1, 0, 0, 0.96)).toBe(1.1)
	end)

	it("lists one slider per sound group the screen sets", function()
		local groups: { string } = {}
		for _, slider in Settings.VOLUMES do
			table.insert(groups, slider.group)
		end
		expect(groups).toEqual({ "Master", "Music", "SFX", "UI" })
	end)
end)
