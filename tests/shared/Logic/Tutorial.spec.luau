--!strict
-- Specs for Tutorial: a step is finished by owning its machine or reaching its level, the current step is the first
-- not finished, and the config check catches steps that cannot work.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local Tutorial = require("../../../src/shared/Logic/Tutorial")

local steps: { any } = {
	{ id = "Belt", kind = "owns", buildable = "StarterConveyor" },
	{ id = "Dropper", kind = "owns", buildable = "CoalDropper" },
	{ id = "Upgrade", kind = "level", buildable = "CoalDropper", level = 2 },
}

describe("Tutorial", function()
	it("finishes an owns step when the machine is owned", function()
		expect(Tutorial.met(steps[1], {}, {})).toBe(false)
		expect(Tutorial.met(steps[1], { StarterConveyor = true }, {})).toBe(true)
		expect(Tutorial.met(steps[1], { StarterConveyor = false }, {})).toBe(false)
	end)

	it("finishes a level step only when the machine reaches the level", function()
		expect(Tutorial.met(steps[3], { CoalDropper = true }, {})).toBe(false)
		expect(Tutorial.met(steps[3], { CoalDropper = true }, { CoalDropper = 2 })).toBe(true)
		expect(Tutorial.met(steps[3], { CoalDropper = true }, { CoalDropper = 5 })).toBe(true)
		-- A level left over in the save without the machine does not count.
		expect(Tutorial.met(steps[3], {}, { CoalDropper = 3 })).toBe(false)
	end)

	it("is on the first step not finished, and past the end when all are", function()
		expect(Tutorial.current(steps, {}, {})).toBe(1)
		expect(Tutorial.current(steps, { StarterConveyor = true }, {})).toBe(2)
		expect(Tutorial.current(steps, { StarterConveyor = true, CoalDropper = true }, {})).toBe(3)
		expect(Tutorial.current(steps, { StarterConveyor = true, CoalDropper = true }, { CoalDropper = 2 })).toBe(4)
	end)

	it("goes back to an earlier step that is not finished, even when a later one is", function()
		expect(Tutorial.current(steps, { CoalDropper = true }, { CoalDropper = 2 })).toBe(1)
	end)

	it("names each step's text with a small first letter", function()
		expect(Tutorial.textKey("NextDropper")).toBe("nextDropper")
		expect(Tutorial.textKey("Belt")).toBe("belt")
	end)

	it("finds no problems in the real config, and every step's text exists", function()
		local tutorial = Config.Engagement.tutorial
		expect(#Tutorial.problems(tutorial, Config.Buildables, Config.Strings.Tutorial)).toBe(0)
		for _, step in tutorial.steps do
			expect(Config.Strings.Tutorial[Tutorial.textKey(step.id)]).never.toBeNil()
		end
	end)

	it("ends in a fresh factory with every step finished by buying the pads in order", function()
		local owned: { [string]: boolean } = {}
		local levels: { [string]: number } = {}
		local tutorial = Config.Engagement.tutorial
		for _, step in tutorial.steps do
			owned[step.buildable] = true
			if step.level then
				levels[step.buildable] = step.level
			end
		end
		expect(Tutorial.current(tutorial.steps, owned, levels)).toBe(#tutorial.steps + 1)
	end)

	it("reports a step whose pad would not show yet, such as a machine that needs one no earlier step buys", function()
		local skipping: { any } = {
			{ id = "Belt", kind = "owns", buildable = "StarterConveyor" },
			{ id = "Furnace", kind = "owns", buildable = "BasicCollector" },
			{ id = "Dropper", kind = "owns", buildable = "CoalDropper" },
			{ id = "NextDropper", kind = "owns", buildable = "TinDropper" },
		}
		local strings = { belt = "a", furnace = "b", dropper = "c", nextDropper = "d" }
		expect(Tutorial.problems({ steps = skipping }, Config.Buildables, strings)).toEqual({
			'Engagement.tutorial.steps[4].buildable: "TinDropper" needs "Washer", which no earlier step buys, so its pad would not show',
		})
	end)

	it("reports unknown machines, missing levels, stray levels, repeated IDs and missing text", function()
		local bad: { any } = {
			{ id = "Belt", kind = "owns", buildable = "NoSuchMachine" },
			{ id = "Belt", kind = "level", buildable = "CoalDropper" },
			{ id = "Extra", kind = "owns", buildable = "CoalDropper", level = 3 },
		}
		local problems = Tutorial.problems({ steps = bad }, Config.Buildables, { belt = "Walk" })
		expect(problems).toEqual({
			'Engagement.tutorial.steps[1].buildable: "NoSuchMachine" is not a buildable',
			'Engagement.tutorial.steps[2].id: "Belt" is used twice',
			"Engagement.tutorial.steps[2].level: a level step needs the level to reach",
			'Engagement.tutorial.steps[2].buildable: no earlier step buys "CoalDropper", so it has no level to raise',
			"Engagement.tutorial.steps[3].level: an owns step has no level; remove it",
			'Engagement.tutorial.steps[3].buildable: "CoalDropper" needs "BasicCollector", which no earlier step buys, so its pad would not show',
			"Strings.Tutorial.extra: missing; every tutorial step needs its text",
		})
	end)
end)
