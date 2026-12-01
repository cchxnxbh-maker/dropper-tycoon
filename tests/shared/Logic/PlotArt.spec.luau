--!strict
-- Specs for PlotArt: the floor covers the plot inside its hazard band, stays on the slab, and is the same every time.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Config = require("../../../src/shared/Config")
local PlotArt = require("../../../src/shared/Logic/PlotArt")

local art, plots = Config.Art, Config.Plots

local function startsWith(text: string, prefix: string): boolean
	return string.sub(text, 1, #prefix) == prefix
end

local function withPrefix(pieces: { any }, prefix: string): { any }
	local found = {}
	for _, piece in pieces do
		if startsWith(piece.name, prefix) then
			table.insert(found, piece)
		end
	end
	return found
end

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

describe("PlotArt", function()
	it("builds the same floor every time", function()
		expect(PlotArt.pieces(art, plots)).toEqual(PlotArt.pieces(art, plots))
	end)

	it("lays a checker of tread plates inside the band, with seams between them", function()
		local pieces = withPrefix(PlotArt.pieces(art, plots), "Plate")
		local look = art.plot
		expect(#pieces).toBe(look.platesPerSide * look.platesPerSide)
		local inner = plots.baseSize / 2 - look.trimWidth
		for _, plate in pieces do
			expect(plate.material).toBe(look.plateMaterial)
			expect(math.abs(plate.x) + plate.sx / 2 <= inner).toBe(true)
			expect(math.abs(plate.z) + plate.sz / 2 <= inner).toBe(true)
			expect(plate.y - plate.sy / 2).toBeCloseTo(0, 1e-9)
		end
		expect(pieces[1].color ~= pieces[2].color).toBe(true)
	end)

	it("rings the plot with a dark band striped in yellow, all inside the plot's edge", function()
		local pieces = PlotArt.pieces(art, plots)
		local half = plots.baseSize / 2
		expect(#withPrefix(pieces, "Hazard")).toBe(4)
		local stripes = withPrefix(pieces, "Stripe")
		expect(#stripes > 40).toBe(true)
		for _, piece in pieces do
			expect(math.abs(piece.x) + piece.sx / 2 <= half + 1e-9 or piece.shape == "Cylinder").toBe(true)
		end
		for _, stripe in stripes do
			expect(stripe.color).toBe(art.colors.trim)
		end
	end)

	it("stands a bollard on each corner", function()
		expect(#withPrefix(PlotArt.pieces(art, plots), "BollardCap")).toBe(4)
	end)

	it("reports a band too wide and seams too wide for the plates", function()
		local wide = copy(art)
		wide.plot.trimWidth = plots.baseSize
		expect(PlotArt.problems(wide, plots)[1]).toBe(
			"Art.plot.trimWidth: the hazard band must leave room for plates inside it"
		)
		local seams = copy(art)
		seams.plot.plateGap = plots.baseSize
		expect(PlotArt.problems(seams, plots)[1]).toBe(
			"Art.plot.plateGap: the seams must be narrower than a plate's share of the floor"
		)
		expect(#PlotArt.problems(art, plots)).toBe(0)
	end)
end)
