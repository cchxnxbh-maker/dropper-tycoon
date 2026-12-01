--!strict
-- PlotArt: the look of each plot's floor (ADR 0027). A factory floor of steel tread plates in a checker of two greys,
-- with dark seams where the slab beneath shows through, inside a band of yellow and black hazard stripes, and a striped
-- bollard at each corner. None of it is gameplay: pads and machines stand on top of it.
--
-- Positions are in studs from the plot's pivot, the centre of the slab's top face, with y up. All sizes come from
-- `Config.Art.plot` and the plot's size from `Config.Plots`.
--
-- Pure Luau: no Roblox types, so Lune tests it.
--
-- State owned: none.
--
-- Usage:
--     for _, piece in PlotArt.pieces(Config.Art, Config.Plots) do
--         Builder.box(piece, plot.pivot, plot.model)
--     end

local FactoryLayout = require("./FactoryLayout")
local Types = require("../Types/Config")

type Box = FactoryLayout.Box

local SIDES = 4 -- const: a square floor has four sides
-- The yellow stripes stand this far proud of the dark band, so the two never flicker.
local STRIPE_LIFT = 0.04 -- const: an art fact; too small to trip over
-- A bollard's yellow body takes this share of its height; the rest is a dark cap.
local BOLLARD_BODY = 0.75 -- const: an art fact; reads as a hazard post
local QUARTER_TURN = 90 -- const: degrees; stands a cylinder (whose axis is its own x) upright

local PlotArt = {}

local function box(
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string
): Box
	return { name = name, x = x, y = y, z = z, sx = sx, sy = sy, sz = sz, color = color }
end

-- The steel plates, in a checker, with a seam of `plateGap` between neighbours and at the band.
local function plates(boxes: { Box }, look: any, half: number)
	local count = look.platesPerSide
	local inner = 2 * (half - look.trimWidth)
	local cell = inner / count
	local size = cell - look.plateGap
	for row = 1, count do
		for column = 1, count do
			local plate = box(
				`Plate{row}_{column}`,
				-inner / 2 + (column - 1 / 2) * cell,
				look.plateThickness / 2,
				-inner / 2 + (row - 1 / 2) * cell,
				size,
				look.plateThickness,
				size,
				look.plateColors[(row + column) % #look.plateColors + 1]
			)
			plate.material = look.plateMaterial
			table.insert(boxes, plate)
		end
	end
end

-- The hazard band: a dark strip along each side, with a yellow stripe on every other `stripeLength` of it.
-- Sides 1 and 2 run the full width along x and own the corners; sides 3 and 4 run along z between them.
local function band(boxes: { Box }, look: any, half: number, yellow: string)
	local trim = look.trimWidth
	local edge = half - trim / 2
	local height = look.plateThickness
	for side = 1, SIDES do
		local alongX = side <= 2
		local offset = if side % 2 == 1 then edge else -edge
		local length = if alongX then 2 * half else 2 * (half - trim)
		local strip = box(
			`Hazard{side}`,
			if alongX then 0 else offset,
			height / 2,
			if alongX then offset else 0,
			if alongX then length else trim,
			height,
			if alongX then trim else length,
			look.hazardDark
		)
		strip.material = "Metal"
		table.insert(boxes, strip)
		-- Stripes are counted from the corner, so every side starts on yellow at the same place.
		local stripes = math.floor(2 * half / look.stripeLength)
		for index = 0, stripes - 1, 2 do
			local from = -half + index * look.stripeLength
			local to = math.min(from + look.stripeLength, half)
			if not alongX then
				-- The long sides already paint the corners.
				from = math.max(from, -half + trim)
				to = math.min(to, half - trim)
			end
			if to > from then
				local middle = (from + to) / 2
				local stripe = box(
					`Stripe{side}_{index // 2 + 1}`,
					if alongX then middle else offset,
					(height + STRIPE_LIFT) / 2,
					if alongX then offset else middle,
					if alongX then to - from else trim,
					height + STRIPE_LIFT,
					if alongX then trim else to - from,
					yellow
				)
				stripe.material = "Metal"
				table.insert(boxes, stripe)
			end
		end
	end
end

-- A bollard at each corner of the band: a yellow post with a dark cap.
local function bollards(boxes: { Box }, look: any, half: number, yellow: string)
	local inset = half - look.trimWidth / 2
	local body = look.bollardHeight * BOLLARD_BODY
	local cap = look.bollardHeight - body
	for corner = 1, SIDES do
		local x = if corner <= 2 then inset else -inset
		local z = if corner % 2 == 1 then inset else -inset
		local post = box(`Bollard{corner}`, x, body / 2, z, body, look.bollardSize, look.bollardSize, yellow)
		post.shape = "Cylinder"
		post.material = "Metal"
		post.rz = QUARTER_TURN
		table.insert(boxes, post)
		local top =
			box(`BollardCap{corner}`, x, body + cap / 2, z, cap, look.bollardSize, look.bollardSize, look.hazardDark)
		top.shape = "Cylinder"
		top.material = "Metal"
		top.rz = QUARTER_TURN
		table.insert(boxes, top)
	end
end

--[[
	Every part of one plot's floor, laid on the slab.
	@param art the art config
	@param plots the plots config, for the plot's size
	@return the parts, in studs from the plot's pivot; the same list every call
]]
function PlotArt.pieces(art: Types.Art, plots: Types.Plots): { Box }
	local look = art.plot
	local half = plots.baseSize / 2
	local boxes: { Box } = {}
	plates(boxes, look, half)
	band(boxes, look, half, art.colors.trim)
	bollards(boxes, look, half, art.colors.trim)
	return boxes
end

--[[
	Checks the floor rules that span several fields.
	@param art the art config
	@param plots the plots config
	@return one readable line per problem, empty when the floor can be built
]]
function PlotArt.problems(art: Types.Art, plots: Types.Plots): { string }
	local problems: { string } = {}
	local look = art.plot
	local inner = plots.baseSize - 2 * look.trimWidth
	if inner <= 0 then
		table.insert(problems, "Art.plot.trimWidth: the hazard band must leave room for plates inside it")
	elseif inner / look.platesPerSide <= look.plateGap then
		table.insert(problems, "Art.plot.plateGap: the seams must be narrower than a plate's share of the floor")
	end
	if look.stripeLength <= 0 then
		table.insert(problems, "Art.plot.stripeLength: must be above 0")
	end
	if #look.plateColors == 0 then
		table.insert(problems, "Art.plot.plateColors: needs at least one colour")
	end
	return problems
end

return PlotArt
