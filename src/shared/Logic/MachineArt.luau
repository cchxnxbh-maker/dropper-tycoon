--!strict
-- MachineArt: the parts that make each machine look like a machine (Phase 2 art pass, ADR 0027). A dropper is a steel
-- hopper on an arm, with a glowing band and a lump of ore in its own colour. A conveyor is a dark frame with a rubber
-- belt between two rails. An upgrader is an arch with a glowing curtain the items pass through. A collector is a brick
-- furnace full of lava, with a chimney.
--
-- Where things go comes from `FactoryLayout` (the line, its points and directions); what they look like comes from
-- `Config.Art`, including each machine's colour in `Art.accents`. Positions are in studs from the plot's pivot, like every layout box.
--
-- Pure Luau: no Roblox types, so Lune tests it.
--
-- State owned: none.
--
-- Usage:
--     for _, piece in MachineArt.pieces(def, Config.Factory, Config.Art) do
--         Builder.box(piece, plot.pivot, model)
--     end

local FactoryLayout = require("./FactoryLayout")
local Types = require("../Types/Config")

type Box = FactoryLayout.Box

-- A quarter turn, for standing a cylinder upright: its axis is its own x.
local UPRIGHT = 90 -- const: degrees in a right angle

local MachineArt = {}

local function piece(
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

-- A block lying along the belt where it runs along x or z: `along` follows the belt, `across` spans it.
local function oriented(
	name: string,
	x: number,
	y: number,
	z: number,
	along: number,
	height: number,
	across: number,
	dx: number,
	color: string
): Box
	if dx ~= 0 then
		return piece(name, x, y, z, along, height, across, color)
	end
	return piece(name, x, y, z, across, height, along, color)
end

-- An upright cylinder standing on `bottom`.
local function column(
	name: string,
	x: number,
	bottom: number,
	z: number,
	width: number,
	height: number,
	color: string
): Box
	local made = piece(name, x, bottom + height / 2, z, height, width, width, color)
	made.shape = "Cylinder"
	made.rz = UPRIGHT
	return made
end

--[[
	A machine's own colour in the theme.
	@param id the machine's ID
	@param art the art config
	@param fallback the colour for a machine the theme has no accent for (config checks refuse that)
	@return the hex colour
]]
function MachineArt.accent(id: string, art: Types.Art, fallback: string): string
	return art.accents[id] or fallback
end

local function accent(def: Types.BuildableDef, art: Types.Art, fallback: string): string
	return MachineArt.accent(def.id, art, fallback)
end

-- Length and unit direction of the run from corner `index` to the next.
local function run(path: { Types.PlotPoint }, index: number): (number, number, number)
	local a, b = path[index], path[index + 1]
	local dx, dz = b.x - a.x, b.z - a.z
	local length = math.abs(dx) + math.abs(dz)
	if length == 0 then
		return 0, 1, 0
	end
	return length, dx / length, dz / length
end

-- Where a rail on one side of run `index` starts and ends, along the run from its first corner. At a bend the rail on
-- the inside stops at the other run's edge, so items can turn, and the rail on the outside reaches round the corner.
-- `reach` is how far a rail stands out from the line's centre.
local function railSpan(
	path: { Types.PlotPoint },
	index: number,
	sideX: number,
	sideZ: number,
	reach: number
): (number, number)
	local length = run(path, index)
	local from, to = 0, length
	if index > 1 then
		-- The run before comes in from behind this one's start, so the inside of that bend faces back along it.
		local _, px, pz = run(path, index - 1)
		from = if sideX * -px + sideZ * -pz > 0 then reach else -reach
	end
	if index < #path - 1 then
		local _, nx, nz = run(path, index + 1)
		to = if sideX * nx + sideZ * nz > 0 then length - reach else length + reach
	end
	return from, to
end

local function conveyor(def: Types.BuildableDef, factory: Types.Factory, art: Types.Art): { Box }
	local line = factory.line
	local path = line.path
	local half = line.width / 2
	local look = art.conveyor
	local rail = look.railThickness
	local railColor = accent(def, art, factory.colors.conveyor)
	local frameTop = line.height - look.beltThickness
	local railHeight = look.railRise + look.beltThickness
	local boxes: { Box } = {}
	local last = #path - 1
	for index = 1, last do
		local length, dx, dz = run(path, index)
		local a = path[index]
		local from = if index == 1 then 0 else half
		local to = if index == last then length else length + half
		local mid = (from + to) / 2
		local x, z = a.x + dx * mid, a.z + dz * mid
		local frame =
			oriented(`Frame{index}`, x, frameTop / 2, z, to - from, frameTop, line.width, dx, art.colors.frame)
		frame.material = "Metal"
		table.insert(boxes, frame)
		local belt = oriented(
			`Belt{index}`,
			x,
			frameTop + look.beltThickness / 2,
			z,
			to - from,
			look.beltThickness,
			line.width,
			dx,
			art.colors.belt
		)
		belt.material = "Rubber"
		table.insert(boxes, belt)
		-- One rail on each side: the left of the belt as it runs, then the right.
		for side = 1, 2 do
			local sign = if side == 1 then 1 else -1
			local sideX, sideZ = -dz * sign, dx * sign
			local railFrom, railTo = railSpan(path, index, sideX, sideZ, half + rail)
			local railMid = (railFrom + railTo) / 2
			local offset = half + rail / 2
			local made = oriented(
				`Rail{index}{if side == 1 then "L" else "R"}`,
				a.x + dx * railMid + sideX * offset,
				line.height + look.railRise - railHeight / 2,
				a.z + dz * railMid + sideZ * offset,
				railTo - railFrom,
				railHeight,
				rail,
				dx,
				railColor
			)
			made.material = "Metal"
			table.insert(boxes, made)
		end
	end
	return boxes
end

local function dropper(def: Types.BuildableDef, factory: Types.Factory, art: Types.Art): { Box }
	local line = factory.line
	local look = art.dropper
	local x, _, z, dx, dz = FactoryLayout.beltPoint(factory, def.params.at)
	-- The post stands beside the belt on its right as the belt runs, clear of the rail, leaving the left for the pad.
	local nx, nz = dz, -dx
	local post = factory.postSize
	local side = line.width / 2 + art.conveyor.railThickness + post / 2
	local size = factory.dropperSize
	local centre = line.height + factory.dropperLift + size / 2
	local top = centre + size / 2
	local color = accent(def, art, factory.colors.dropper)
	local steel = art.colors.steel

	local postPart = piece("Post", x + nx * side, top / 2, z + nz * side, post, top, post, steel)
	postPart.material = "Metal"
	local arm = oriented("Arm", x + nx * side / 2, top - post / 2, z + nz * side / 2, post, post, side, dx, steel)
	-- The arm runs across the belt, so swap what `oriented` thinks is along and across.
	arm.sx, arm.sz = arm.sz, arm.sx
	arm.material = "Metal"
	local hopper = piece("Hopper", x, centre, z, size, size, size, steel)
	hopper.material = "DiamondPlate"
	local bandWidth = size + post / 2
	local band = piece("Band", x, centre, z, bandWidth, look.bandHeight, bandWidth, color)
	band.material = "Neon"
	local nozzleWidth = size * look.nozzleScale
	local nozzle =
		column("Nozzle", x, centre - size / 2 - look.nozzleLength, z, nozzleWidth, look.nozzleLength, art.colors.frame)
	nozzle.material = "Metal"
	local oreSize = size * look.oreScale
	local ore = piece("Ore", x, top + oreSize / 2, z, oreSize, oreSize, oreSize, color)
	ore.shape = "Ball"
	ore.material = "Glass"
	return { postPart, arm, hopper, band, nozzle, ore }
end

local function upgrader(def: Types.BuildableDef, factory: Types.Factory, art: Types.Art): { Box }
	local line = factory.line
	local look = art.upgrader
	local x, _, z, dx, dz = FactoryLayout.beltPoint(factory, def.params.at)
	local nx, nz = -dz, dx
	local post = factory.postSize
	local side = line.width / 2 + art.conveyor.railThickness + post / 2
	local top = line.height + factory.upgraderClearance
	local span = 2 * side + post
	local color = accent(def, art, factory.colors.upgrader)
	local boxes: { Box } = {}
	for index = 1, 2 do
		local sign = if index == 1 then 1 else -1
		local px, pz = x + nx * side * sign, z + nz * side * sign
		local made = piece(if index == 1 then "PostA" else "PostB", px, top / 2, pz, post, top, post, art.colors.steel)
		made.material = "Metal"
		table.insert(boxes, made)
		local foot = piece(
			if index == 1 then "FootA" else "FootB",
			px,
			look.footHeight / 2,
			pz,
			look.footSize,
			look.footHeight,
			look.footSize,
			art.colors.frame
		)
		foot.material = "Metal"
		table.insert(boxes, foot)
	end
	local bar = oriented("Bar", x, top + post / 2, z, post, post, span, dx, color)
	bar.material = "Metal"
	table.insert(boxes, bar)
	local beam = oriented(
		"Beam",
		x,
		line.height + factory.upgraderClearance / 2,
		z,
		look.beamThickness,
		factory.upgraderClearance,
		line.width,
		dx,
		color
	)
	beam.material = "Neon"
	beam.transparency = look.beamTransparency
	beam.solid = false
	beam.lightRange = look.lightRange
	beam.lightBrightness = look.lightBrightness
	table.insert(boxes, beam)
	return boxes
end

local function collector(def: Types.BuildableDef, factory: Types.Factory, art: Types.Art): { Box }
	local look = art.collector
	local size = factory.collectorSize
	local x, z = FactoryLayout.collectorPoint(factory)
	local rimTop = factory.line.height + 1 -- const: the rim stands one stud above the belt so items drop in
	local _, _, _, dx, dz = FactoryLayout.beltPoint(factory, FactoryLayout.length(factory))
	local nx, nz = dz, -dx
	local lavaTop = rimTop - look.rimRise
	local rim = look.rimThickness
	local frame = art.colors.frame

	local body = piece("Body", x, lavaTop / 2, z, size, lavaTop, size, art.colors.brick)
	body.material = "Brick"
	local lavaSize = size - 2 * rim
	local lava = piece("Lava", x, lavaTop, z, lavaSize, rim, lavaSize, accent(def, art, factory.colors.collector))
	lava.material = "Neon"
	lava.lightRange = look.lightRange
	lava.lightBrightness = look.lightBrightness
	local boxes = { body, lava }
	local wallHeight = look.rimRise + rim
	local wallY = rimTop - wallHeight / 2
	local edge = size / 2 - rim / 2
	local walls = {
		piece("RimA", x, wallY, z + edge, size, wallHeight, rim, frame),
		piece("RimB", x, wallY, z - edge, size, wallHeight, rim, frame),
		piece("RimC", x + edge, wallY, z, rim, wallHeight, size - 2 * rim, frame),
		piece("RimD", x - edge, wallY, z, rim, wallHeight, size - 2 * rim, frame),
	}
	for _, wall in walls do
		wall.material = "Metal"
		table.insert(boxes, wall)
	end
	-- The chimney rises from the far corner on the belt's right, away from where items fall in.
	local reach = size / 2 - look.chimneyWidth / 2
	local chimney = column(
		"Chimney",
		x + dx * reach + nx * reach,
		rimTop,
		z + dz * reach + nz * reach,
		look.chimneyWidth,
		look.chimneyHeight,
		art.colors.brick
	)
	chimney.material = "Brick"
	table.insert(boxes, chimney)
	return boxes
end

--[[
	The parts that show one machine.
	@param def the machine's definition; its kind decides the model, its accent in `Art.accents` the colour
	@param factory the factory config, for where the line runs
	@param art the art config, for sizes and colours
	@return the parts, empty for a kind with no model yet
]]
function MachineArt.pieces(def: Types.BuildableDef, factory: Types.Factory, art: Types.Art): { Box }
	if def.kind == "Conveyor" then
		return conveyor(def, factory, art)
	elseif def.kind == "Collector" then
		return collector(def, factory, art)
	elseif def.kind == "Dropper" then
		return dropper(def, factory, art)
	elseif def.kind == "Upgrader" then
		return upgrader(def, factory, art)
	end
	return {}
end

return MachineArt
