--!strict
-- Specs for Meadow: the same flowers every time, standing on the terrain grass, and none where it is not clear.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local Meadow = require("../../../src/shared/Logic/Meadow")

local art = Config.Art

local function always(): boolean
	return true
end

local function count(pieces: { any }, prefix: string): number
	local found = 0
	for _, piece in pieces do
		if string.sub(piece.name, 1, #prefix) == prefix then
			found += 1
		end
	end
	return found
end

describe("Meadow", function()
	it("grows the same meadow every time", function()
		expect(Meadow.pieces(art, always)).toEqual(Meadow.pieces(art, always))
	end)

	it("grows every flower when everywhere is clear, each on a stem standing on the grass", function()
		local pieces = Meadow.pieces(art, always)
		local meadow = art.meadow
		expect(count(pieces, "Flower")).toBe(meadow.flowerClusters * meadow.flowersPerCluster)
		expect(count(pieces, "Stem")).toBe(meadow.flowerClusters * meadow.flowersPerCluster)
		local top = art.scenery.groundLift + art.scenery.terrainLift
		for _, piece in pieces do
			expect(piece.solid).toBe(false)
			if string.sub(piece.name, 1, 4) == "Stem" then
				expect(piece.y - piece.sy / 2).toBeCloseTo(top, 1e-9)
			end
		end
	end)

	it("grows nothing where it is not clear", function()
		expect(#Meadow.pieces(art, function()
			return false
		end)).toBe(0)
	end)

	it("has no problems with the default config", function()
		expect(#Meadow.problems(art)).toBe(0)
	end)
end)
