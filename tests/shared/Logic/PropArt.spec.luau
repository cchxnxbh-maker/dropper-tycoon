--!strict
-- Specs for PropArt: the pad keeps its layout place and takes the theme's look, the frame hugs the pad without
-- touching the belt, the sign and board stands sit round their faces with their feet on the ground, the coin is a
-- thin disc, and bad values are reported.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local FactoryLayout = require("../../../src/shared/Logic/FactoryLayout")
local PropArt = require("../../../src/shared/Logic/PropArt")

local art, factory, plots = Config.Art, Config.Factory, Config.Plots
local BOARD_THICKNESS = 1

-- Roblox names the stand pieces use; each must be real, as Pieces looks them up by name.
local MATERIALS = { Metal = true, Neon = true, SmoothPlastic = true, Foil = true }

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

local function named(pieces: { any }, name: string): any
	for _, piece in pieces do
		if piece.name == name then
			return piece
		end
	end
	error(`no piece named {name}`)
end

local function bottom(piece: any): number
	return piece.y - piece.sy / 2
end

describe("PropArt", function()
	it("puts the pad where the layout does, in the theme's pad colour", function()
		local def = Config.Buildables.CoalDropper
		local pad = PropArt.pad(def, factory, art)
		local layout = FactoryLayout.pad(def, factory)
		expect({ pad.x, pad.y, pad.z, pad.sx, pad.sy, pad.sz }).toEqual({
			layout.x,
			layout.y,
			layout.z,
			layout.sx,
			layout.sy,
			layout.sz,
		})
		expect(pad.color).toBe(art.signals.pad)
		expect(pad.material).toBe(art.pads.material)
		expect(pad.solid).toBeNil()
	end)

	it("frames the pad from the ground up, within the gap to the belt, without blocking anyone", function()
		local frame = PropArt.padFrame(factory, art)
		expect(#frame).toBe(8)
		local reach = factory.padSize / 2 + art.pads.frameWidth
		for _, piece in frame do
			expect(piece.solid).toBe(false)
			expect(bottom(piece)).toBeCloseTo(-factory.padThickness / 2, 1e-9)
			expect(math.abs(piece.x) + piece.sx / 2 <= reach + art.pads.cornerSize).toBe(true)
			expect(MATERIALS[piece.material] == true).toBe(true)
		end
		expect(reach - factory.padSize / 2 < factory.padGap).toBe(true)
	end)

	it("stands the sign's posts on the plot, either side of the sign", function()
		local stand = PropArt.signStand(art, plots)
		local front = -plots.baseSize / 2
		for _, side in { -1, 1 } do
			local post = named(stand, `Post{side}`)
			local foot = named(stand, `Foot{side}`)
			expect(bottom(post)).toBeCloseTo(0, 1e-9)
			expect(bottom(foot)).toBeCloseTo(0, 1e-9)
			expect(foot.z - foot.sz / 2 >= front - 1e-9).toBe(true)
			expect(side * post.x > plots.signWidth / 2).toBe(true)
			expect(named(stand, `Lamp{side}`).lightRange).toBe(art.sign.lightRange)
		end
		local top = named(stand, "FrameTop")
		expect(bottom(top)).toBeCloseTo(plots.signLift + plots.signHeight, 1e-9)
		local frameBottom = named(stand, "FrameBottom")
		expect(frameBottom.y + frameBottom.sy / 2).toBeCloseTo(plots.signLift, 1e-9)
	end)

	it("centres the board's stand on the board", function()
		local board = Config.Engagement.leaderboard
		local stand = PropArt.boardStand(art, board, BOARD_THICKNESS)
		local left, right = named(stand, "Post-1"), named(stand, "Post1")
		expect((left.x + right.x) / 2).toBeCloseTo(board.centre.x, 1e-9)
		expect(left.z).toBe(board.centre.z)
		expect(named(stand, "Cap").color).toBe(art.colors.trim)
		for _, piece in stand do
			expect(piece.solid).toBe(false)
		end
	end)

	it("makes the cash drop a thin gold disc that can be walked through", function()
		local coin = PropArt.coin(art, Config.Bonus.drops)
		expect(coin.shape).toBe("Cylinder")
		expect(coin.sx).toBe(art.coin.thickness)
		expect(coin.sy).toBe(Config.Bonus.drops.size)
		expect(coin.color).toBe(art.coin.color)
		expect(coin.solid).toBe(false)
	end)

	it("has no problems with the shipped config", function()
		expect(PropArt.problems(art, factory)).toEqual({})
	end)

	it("reports a frame wider than the gap to the belt, and too few medal colours", function()
		local bad = copy(art)
		bad.pads.frameWidth = factory.padGap
		bad.board.rankColors = { "#FFFFFF" }
		expect(#PropArt.problems(bad, factory)).toBe(2)
	end)
end)
