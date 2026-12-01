--!strict
-- Specs for MachineArt: every kind has a model that sits where the line says, turns with the belt, leaves room for
-- items at the bends, takes the machine's own colour, and uses only shapes and materials Roblox has.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local MachineArt = require("../../../src/shared/Logic/MachineArt")
local Purchase = require("../../../src/shared/Logic/Purchase")

local art = Config.Art

-- A small line with one bend: 20 studs along +x, then 10 along +z.
local bent: any = table.clone(Config.Factory)
bent.line = { path = { { x = 0, z = 0 }, { x = 20, z = 0 }, { x = 20, z = 10 } }, height = 3, width = 4 }

local function def(id: string, kind: string, params: { [string]: number }, accent: string?): any
	return { id = id, kind = kind, tier = 1, price = 0, requires = {}, line = "Main", params = params, accent = accent }
end

local function named(pieces: { any }, name: string): any
	for _, piece in pieces do
		if piece.name == name then
			return piece
		end
	end
	error(`no piece named {name}`)
end

-- Material and shape names the game uses; each must be a real Roblox one, as Builder looks them up by name.
local MATERIALS = {
	Brick = true,
	DiamondPlate = true,
	Glass = true,
	Metal = true,
	Neon = true,
	Rubber = true,
}
local SHAPES = { Block = true, Cylinder = true, Ball = true }

describe("MachineArt", function()
	it("lays a frame and a belt per run, filling each bend exactly once", function()
		local belt = MachineArt.pieces(def("Belt", "Conveyor", { speed = 8 }), bent, art)
		expect(#belt).toBe(8)
		local frame, second = named(belt, "Frame1"), named(belt, "Belt2")
		-- The first run reaches half a belt past the bend; the second starts half a belt after it.
		expect({ frame.x, frame.z, frame.sx, frame.sz }).toEqual({ 11, 0, 22, 4 })
		expect({ second.x, second.z, second.sx, second.sz }).toEqual({ 20, 6, 4, 8 })
		-- The belt's top is the line's height, where items ride.
		expect(second.y + second.sy / 2).toBeCloseTo(bent.line.height, 1e-9)
	end)

	it("stops the inside rail before a bend and runs the outside rail round it", function()
		local belt = MachineArt.pieces(def("Belt", "Conveyor", { speed = 8 }), bent, art)
		-- The first run goes along +x and turns to +z, so its left rail (+z side) is on the inside.
		local inside, outside = named(belt, "Rail1L"), named(belt, "Rail1R")
		expect(inside.z > 0 and outside.z < 0).toBe(true)
		expect(inside.x + inside.sx / 2 <= 20 - bent.line.width / 2).toBe(true)
		expect(outside.x + outside.sx / 2 >= 20 + bent.line.width / 2).toBe(true)
		-- Rails stand above the belt, so items look held in.
		expect(inside.y + inside.sy / 2 > bent.line.height).toBe(true)
	end)

	it("hangs a dropper over the belt with its post on the belt's right", function()
		local dropper =
			MachineArt.pieces(def("Coal", "Dropper", { itemValue = 1, interval = 1, at = 25, perLevel = 0 }), bent, art)
		local hopper, post, ore = named(dropper, "Hopper"), named(dropper, "Post"), named(dropper, "Ore")
		expect({ hopper.x, hopper.z }).toEqual({ 20, 5 })
		expect(hopper.y > bent.line.height).toBe(true)
		-- On a run along +z the right is +x.
		expect(post.x > 20 + bent.line.width / 2 and post.z == 5).toBe(true)
		expect(ore.y > hopper.y).toBe(true)
	end)

	it("spans an upgrader's bar across the belt, with a glowing curtain items pass through", function()
		local up = MachineArt.pieces(def("Wash", "Upgrader", { multiplier = 2, at = 25, perLevel = 0 }), bent, art)
		local bar = named(up, "Bar")
		expect(bar.sx > bar.sz).toBe(true)
		local straight = MachineArt.pieces(def("Wash", "Upgrader", { multiplier = 2, at = 5, perLevel = 0 }), bent, art)
		expect(named(straight, "Bar").sz > named(straight, "Bar").sx).toBe(true)
		local beam = named(up, "Beam")
		expect(beam.solid).toBe(false)
		expect(beam.material).toBe("Neon")
		expect(beam.lightRange ~= nil).toBe(true)
	end)

	it("puts the furnace just past the end of the line, full of glowing lava", function()
		local bin = MachineArt.pieces(def("Bin", "Collector", { multiplier = 1, perLevel = 0 }), bent, art)
		local body, lava = named(bin, "Body"), named(bin, "Lava")
		expect({ body.x, body.z }).toEqual({ 20, 10 + bent.collectorSize / 2 })
		-- Its rim stands above the belt, so items drop in.
		expect(named(bin, "RimA").y + named(bin, "RimA").sy / 2 > bent.line.height).toBe(true)
		expect(lava.material).toBe("Neon")
		expect(lava.lightRange ~= nil).toBe(true)
	end)

	it("colours a machine by its accent, or by its kind's colour without one", function()
		local params = { itemValue = 1, interval = 1, at = 5, perLevel = 0 }
		expect(named(MachineArt.pieces(def("Ruby", "Dropper", params, "#E0245E"), bent, art), "Band").color).toBe(
			"#E0245E"
		)
		expect(named(MachineArt.pieces(def("Plain", "Dropper", params), bent, art), "Band").color).toBe(
			bent.colors.dropper
		)
	end)

	it("has no model for a kind it does not know", function()
		expect(#MachineArt.pieces(def("Odd", "Furnace", {}), bent, art)).toBe(0)
	end)

	it("gives every real machine uniquely named parts with real shapes and materials", function()
		for _, id in Purchase.sortedIds(Config.Buildables) do
			local seen: { [string]: boolean } = {}
			local pieces = MachineArt.pieces(Config.Buildables[id], Config.Factory, art)
			expect(#pieces > 0).toBe(true)
			for _, piece in pieces do
				expect(seen[piece.name]).toBe(nil)
				seen[piece.name] = true
				expect(MATERIALS[piece.material or "Metal"]).toBe(true)
				expect(SHAPES[piece.shape or "Block"]).toBe(true)
				expect(piece.sx > 0 and piece.sy > 0 and piece.sz > 0).toBe(true)
			end
		end
	end)
end)
