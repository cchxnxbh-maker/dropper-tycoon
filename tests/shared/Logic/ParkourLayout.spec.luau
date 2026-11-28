--!strict
-- Specs for ParkourLayout: the course spirals up to a bigger finish platform, and a course that cannot be climbed or
-- runs into the plots is reported in plain words.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local ParkourLayout = require("../../../src/shared/Logic/ParkourLayout")

local function course(overrides: { [string]: any }): any
	local parkour = table.clone(Config.Bonus.parkour) :: any
	for key, value in overrides do
		parkour[key] = value
	end
	local bonus = table.clone(Config.Bonus) :: any
	bonus.parkour = parkour
	return bonus
end

describe("ParkourLayout", function()
	it("builds one platform per step, each higher than the last, ending with the finish", function()
		local parkour = Config.Bonus.parkour
		local boxes = ParkourLayout.platforms(parkour)
		expect(#boxes).toBe(parkour.count)
		for index = 2, #boxes do
			expect(boxes[index].y > boxes[index - 1].y).toBe(true)
		end
		local last = boxes[#boxes]
		expect(last.name).toBe("Finish")
		expect(last.sx).toBe(parkour.finishSize)
		expect(last.color).toBe(parkour.colors.finish)
	end)

	it("puts the finish point on top of the finish platform", function()
		local parkour = Config.Bonus.parkour
		local boxes = ParkourLayout.platforms(parkour)
		local last = boxes[#boxes]
		local x, y, z = ParkourLayout.finish(parkour)
		expect(x).toBeCloseTo(last.x, 1e-9)
		expect(z).toBeCloseTo(last.z, 1e-9)
		expect(y).toBeCloseTo(last.y + last.sy / 2, 1e-9)
	end)

	it("tells the start platform from the ground and the rest of the course", function()
		local parkour = Config.Bonus.parkour
		local first = ParkourLayout.platforms(parkour)[1]
		local top = first.y + first.sy / 2
		expect(ParkourLayout.where(parkour, first.x, top + 3, first.z)).toBe("start")
		expect(ParkourLayout.where(parkour, first.x + 50, parkour.firstHeight + 0.5, first.z)).toBe("ground")
		local x, y, z = ParkourLayout.finish(parkour)
		expect(ParkourLayout.where(parkour, x, y + 3, z)).toBe("course")
	end)

	it("finds no problem with the real config", function()
		expect(ParkourLayout.problems(Config.Bonus, Config.Plots)).toEqual({})
	end)

	it("reports steps too high, gaps too wide, turns too low and a course in the plots", function()
		expect(ParkourLayout.problems(course({ rise = 8 }), Config.Plots)).toEqual({
			"Bonus.parkour.rise: at most 6 studs, or the next platform cannot be reached",
		})
		expect(
			ParkourLayout.problems(
				course({ angleStep = 90, radius = 24, platformSize = 7, finishSize = 12 }),
				Config.Plots
			)[1]
		).toBe("Bonus.parkour: platforms are 24 studs apart, more than a jump (10)")
		expect(ParkourLayout.problems(course({ rise = 0.5 }), Config.Plots)).toEqual({
			"Bonus.parkour: each turn of the spiral must climb at least 8 studs",
		})
		expect(ParkourLayout.problems(course({ centre = { x = 150, z = 0 } }), Config.Plots)).toEqual({
			"Bonus.parkour: the course must stand inside the ring of plots",
		})
	end)
end)
