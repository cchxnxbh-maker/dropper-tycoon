--!strict
-- Specs for Goals: stats count owned machines and levels bought, the list shows the next goals in order, and every
-- reached goal is paid, not only those shown.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local Goals = require("../../../src/shared/Logic/Goals")

local function goal(id: string, kind: string, target: number): any
	return { id = id, kind = kind, target = target, reward = { worthSeconds = 10, minCash = 1 } }
end

local list = {
	goal("Three", "machines", 3),
	goal("Level", "levels", 1),
	goal("Rich", "cash", 500),
	goal("Fast", "income", 100),
	goal("Climb", "parkour", 1),
}

describe("Goals", function()
	it("counts owned machines, levels bought above 1, and whether the parkour was climbed", function()
		local stats = Goals.stats({ A = true, B = true, C = false }, { A = 3, B = 2 }, 12.5, 40, 0)
		expect(stats).toEqual({ machines = 2, levels = 3, income = 12.5, cash = 40, parkour = 0 })
		expect(Goals.stats({}, {}, 0, 0, 51.2).parkour).toBe(1)
	end)

	it("shows the first goals not done, in order", function()
		local shown = Goals.current(list, { Three = true }, 2)
		expect({ shown[1].id, shown[2].id }).toEqual({ "Level", "Rich" })
		local all = {}
		for _, entry in list do
			all[entry.id] = true
		end
		expect(#Goals.current(list, all, 3)).toBe(0)
	end)

	it("pays every reached goal, shown or not, and never a goal already done", function()
		local stats = Goals.stats({ A = true, B = true, C = true }, {}, 150, 10, 0)
		local reached = Goals.reached(list, {}, stats)
		expect({ reached[1].id, reached[2].id }).toEqual({ "Three", "Fast" })
		expect(#Goals.reached(list, { Three = true, Fast = true }, stats)).toBe(0)
		expect(Goals.value(list[3], stats)).toBe(10)
		expect(Goals.value(list[1], Goals.stats({ A = true, B = true, C = true, D = true }, {}, 0, 0, 0))).toBe(3)
	end)

	it("has unique goal IDs in the real config", function()
		local seen = {}
		for _, entry in Config.Engagement.goals do
			expect(seen[entry.id]).toBeNil()
			seen[entry.id] = true
		end
	end)
end)
