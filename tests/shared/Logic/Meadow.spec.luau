--!strict
-- Specs for Meadow: the same meadow every time, patches flat under the paths, and nothing standing where it is not clear.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local Meadow = require("../../../src/shared/Logic/Meadow")

local art = Config.Art

local function startsWith(text: string, prefix: string): boolean
	return string.sub(text, 1, #prefix) == prefix
end

local function always(): boolean
	return true
end

local function count(pieces: { any }, prefix: string): number
	local found = 0
	for _, piece in pieces do
		if startsWith(piece.name, prefix) then
			found += 1
		end
	end
	return found
end

describe("Meadow", function()
	it("grows the same meadow every time", function()
		expect(Meadow.pieces(art, always)).toEqual(Meadow.pieces(art, always))
	end)

	it("grows every patch, tuft and flower when everywhere is clear", function()
		local pieces = Meadow.pieces(art, always)
		local meadow = art.meadow
		expect(count(pieces, "Tuft")).toBe(meadow.tufts * 3)
		expect(count(pieces, "Flower")).toBe(meadow.flowerClusters * meadow.flowersPerCluster)
		expect(count(pieces, "Stem")).toBe(meadow.flowerClusters * meadow.flowersPerCluster)
		expect(count(pieces, "Patch") >= meadow.patches).toBe(true)
	end)

	it("lays patches flat on the grass, under the paths' top", function()
		local pathTop = art.scenery.groundLift + art.scenery.pavingThickness / 2
		for _, piece in Meadow.pieces(art, always) do
			if startsWith(piece.name, "Patch") then
				expect(piece.y - piece.sx / 2 >= art.scenery.groundLift - 1e-9).toBe(true)
				expect(piece.y + piece.sx / 2 < pathTop).toBe(true)
			end
			expect(piece.solid).toBe(false)
		end
	end)

	it("stands nothing where it is not clear, but still lays the patches", function()
		local pieces = Meadow.pieces(art, function()
			return false
		end)
		expect(count(pieces, "Tuft")).toBe(0)
		expect(count(pieces, "Flower")).toBe(0)
		expect(count(pieces, "Patch") > 0).toBe(true)
	end)

	it("has no problems with the default config", function()
		expect(#Meadow.problems(art)).toBe(0)
	end)
end)
