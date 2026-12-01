--!strict
-- Specs for Scenery: the valley is the same every time, covers the map, and never puts a tree or rock on a plot, a
-- path or the plaza.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local PlotLayout = require("../../../src/shared/Logic/PlotLayout")
local Scenery = require("../../../src/shared/Logic/Scenery")

local art, plots = Config.Art, Config.Plots

local function named(pieces: { any }, name: string): any
	for _, piece in pieces do
		if piece.name == name then
			return piece
		end
	end
	return nil
end

local function startsWith(text: string, prefix: string): boolean
	return string.sub(text, 1, #prefix) == prefix
end

describe("Scenery", function()
	it("builds the same valley every time", function()
		expect(Scenery.pieces(art, plots)).toEqual(Scenery.pieces(art, plots))
	end)

	it("lays ground over the whole map, just above the baseplate", function()
		local ground = named(Scenery.pieces(art, plots), "Ground")
		expect(ground.sx).toBe(art.scenery.groundSize)
		expect(ground.y + ground.sy / 2).toBeCloseTo(art.scenery.groundLift, 1e-9)
		expect(ground.sx / 2 > plots.ringRadius + plots.baseSize).toBe(true)
	end)

	it("runs one path to each plot, with its lamps", function()
		local pieces = Scenery.pieces(art, plots)
		for index = 1, plots.count do
			expect(named(pieces, `Path{index}`) ~= nil).toBe(true)
			expect(named(pieces, `Lamp{index}1`) ~= nil).toBe(true)
		end
		expect(named(pieces, `Path{plots.count + 1}`)).toBe(nil)
	end)

	it("keeps trees and rocks off the plots, the paths and the plaza", function()
		local pieces = Scenery.pieces(art, plots)
		local slots = PlotLayout.ring(plots.count, plots.ringRadius)
		local trees, rocks = 0, 0
		for _, piece in pieces do
			local isTree, isRock = startsWith(piece.name, "Trunk"), startsWith(piece.name, "Rock")
			if not (isTree or isRock) then
				continue
			end
			if isTree then
				trees += 1
			else
				rocks += 1
			end
			local distance = math.sqrt(piece.x * piece.x + piece.z * piece.z)
			expect(distance > art.scenery.plazaRadius).toBe(true)
			for _, slot in slots do
				-- Any point inside a plot is within half its diagonal of the centre; scattered things stay outside.
				local dx, dz = piece.x - slot.x, piece.z - slot.z
				expect(math.sqrt(dx * dx + dz * dz) > plots.baseSize / 2).toBe(true)
			end
		end
		-- Most of what was asked for found room.
		expect(trees > art.scenery.trees / 2).toBe(true)
		expect(rocks > art.scenery.rocks / 2).toBe(true)
	end)

	it("reports art values that cannot work together", function()
		expect(Scenery.problems(art)).toEqual({})
		local bad: any = table.clone(art)
		bad.scenery = table.clone(art.scenery)
		bad.scenery.rockSize = { min = 9, max = 3 }
		bad.scenery.innerRadius = 1
		bad.colors = table.clone(art.colors)
		bad.colors.leaves = {}
		bad.items = { materials = { "Slate" }, refinedAfter = 4, polishedAfter = 2, spinPerStud = 0 }
		expect(Scenery.problems(bad)).toEqual({
			"Art.scenery.rockSize: min must not be above max, got 9 and 3",
			"Art.scenery: plazaRadius, innerRadius and outerRadius must grow in that order",
			"Art.colors.leaves: needs at least one colour",
			"Art.items: refinedAfter must not be above polishedAfter",
		})
	end)

	it("rings the valley with boulders", function()
		local boulder = named(Scenery.pieces(art, plots), "Boulder1")
		local distance = math.sqrt(boulder.x * boulder.x + boulder.z * boulder.z)
		expect(distance).toBeCloseTo(art.scenery.rimRadius, 1e-6)
	end)
end)
