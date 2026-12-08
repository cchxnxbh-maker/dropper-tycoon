--!strict
-- Specs for TowerArt: the platforms keep their layout places and stay solid, climb through the theme's colours, the
-- chimney stands in the middle up past the finish, the dressing is not solid, and a chimney too wide is reported.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local ParkourLayout = require("../../../src/shared/Logic/ParkourLayout")
local TowerArt = require("../../../src/shared/Logic/TowerArt")

local art, parkour = Config.Art, Config.Bonus.parkour

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in value do
		out[key] = copy(inner)
	end
	return out
end

local function byName(pieces: { any }): { [string]: any }
	local found = {}
	for _, piece in pieces do
		expect(found[piece.name]).toBeNil()
		found[piece.name] = piece
	end
	return found
end

describe("TowerArt", function()
	it("keeps every platform where the layout puts it, solid, with unique piece names", function()
		local pieces = byName(TowerArt.pieces(parkour, art))
		for _, platform in ParkourLayout.platforms(parkour) do
			local piece = pieces[platform.name]
			expect({ piece.x, piece.y, piece.z, piece.sx, piece.sy, piece.sz }).toEqual({
				platform.x,
				platform.y,
				platform.z,
				platform.sx,
				platform.sy,
				platform.sz,
			})
			expect(piece.solid).toBeNil()
		end
	end)

	it("starts green, ends gold, and climbs through the ore colours in between", function()
		local pieces = byName(TowerArt.pieces(parkour, art))
		expect(pieces.Platform1.color).toBe(art.tower.start)
		expect(pieces.Finish.color).toBe(art.tower.finish)
		local colors = art.tower.platformColors
		expect(TowerArt.platformColor(colors, 1, parkour.count)).toBe(colors[1])
		expect(TowerArt.platformColor(colors, parkour.count, parkour.count)).toBe(colors[#colors])
		expect(pieces[`Platform{parkour.count - 1}`].color).toBe(colors[#colors])
	end)

	it("stands the chimney in the middle, from the ground to above the finish, with a beacon on top", function()
		local pieces = byName(TowerArt.pieces(parkour, art))
		local chimney = pieces.Chimney
		local _, finishTop = ParkourLayout.finish(parkour)
		expect(chimney.x).toBe(parkour.centre.x)
		expect(chimney.z).toBe(parkour.centre.z)
		expect(chimney.y - chimney.sx / 2).toBeCloseTo(0, 1e-9)
		expect(chimney.y + chimney.sx / 2).toBeCloseTo(finishTop + art.tower.columnOverhang, 1e-9)
		expect(chimney.solid).toBeNil()
		expect(pieces.Beacon.lightRange).toBe(art.tower.beaconRange)
		expect(pieces.Band1 ~= nil).toBe(true)
	end)

	it("makes nothing but the platforms and the chimney solid", function()
		local platforms: { [string]: boolean } = { Chimney = true }
		for _, platform in ParkourLayout.platforms(parkour) do
			platforms[platform.name] = true
		end
		for _, piece in TowerArt.pieces(parkour, art) do
			if not platforms[piece.name] then
				expect(piece.solid).toBe(false)
			end
		end
	end)

	it("has no problems with the shipped config", function()
		expect(TowerArt.problems(parkour, art)).toEqual({})
	end)

	it("reports a chimney that reaches the platforms, and no platform colours", function()
		local bad = copy(art)
		bad.tower.columnRadius = parkour.radius
		bad.tower.platformColors = {}
		expect(#TowerArt.problems(parkour, bad)).toBe(2)
	end)
end)
