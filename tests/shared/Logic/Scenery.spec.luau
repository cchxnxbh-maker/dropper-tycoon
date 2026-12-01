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
		bad.horizon = table.clone(art.horizon)
		bad.horizon.hillRadius = { min = 10, max = 500 }
		expect(Scenery.problems(bad)).toEqual({
			"Art.scenery.rockSize: min must not be above max, got 9 and 3",
			"Art.scenery: plazaRadius, innerRadius and outerRadius must grow in that order",
			"Art.colors.leaves: needs at least one colour",
			"Art.horizon.hillRadius: hills must start beyond Art.scenery.outerRadius",
			"Art.items: refinedAfter must not be above polishedAfter",
		})
	end)

	it("rings the valley with hills, and rounded mountains with snow caps beyond them", function()
		local pieces = Scenery.pieces(art, plots)
		local hill, rock, snow = named(pieces, "Hill1"), named(pieces, "Mountain1"), named(pieces, "Snow1")
		local function out(piece: any): number
			return math.sqrt(piece.x * piece.x + piece.z * piece.z)
		end
		expect(out(hill) >= art.horizon.hillRadius.min and out(hill) <= art.horizon.hillRadius.max).toBe(true)
		expect(out(rock) > art.horizon.hillRadius.max).toBe(true)
		expect(rock.shape).toBe("Ellipsoid")
		-- The cap's top stands just above the dome's, and it covers less of the dome than the whole.
		local rockTop, snowTop = rock.y + rock.sy / 2, snow.y + snow.sy / 2
		expect(snowTop > rockTop).toBe(true)
		expect(snowTop - rockTop < rock.sy / 20).toBe(true)
		expect(snow.sx < rock.sx and snow.sz < rock.sz).toBe(true)
		local mountains = 0
		for _, piece in pieces do
			if string.match(piece.name, "^Mountain%d+$") then
				mountains += 1
			end
		end
		expect(mountains).toBe(art.horizon.mountains)
	end)

	it("lays terrain grass over the valley and clears it from every plot, path and the plaza", function()
		local terrain = Scenery.terrain(art, plots)
		local top = art.scenery.groundLift + art.scenery.terrainLift
		expect(terrain.grass.y + terrain.grass.sy / 2).toBeCloseTo(top, 1e-9)
		expect(terrain.grass.sx).toBe(art.scenery.groundSize)
		expect(#terrain.clearings).toBe(2 * plots.count + 1)
		for _, clearing in terrain.clearings do
			-- Each clearing reaches above the grass's top and below its bottom.
			local height = if clearing.shape == "Cylinder" then clearing.sx else clearing.sy
			expect(clearing.y + height / 2 > top).toBe(true)
			expect(clearing.y - height / 2 < top - art.scenery.terrainDepth).toBe(true)
		end
		local plot = terrain.clearings[1]
		expect(plot.sx > plots.baseSize).toBe(true)
	end)
end)
