--!strict
-- Scenery: the valley round the plots (Phase 2 art pass, ADR 0027). A grass floor over the baseplate, a paved plaza in
-- the middle, a path from the plaza to each plot with lamps along it, trees and rocks scattered between the plots,
-- a meadow of patches, tufts and flowers from `Logic/Meadow`, and, from `Logic/Horizon`, hills and mountains beyond the rim. None of it is gameplay; it is there so the world looks like a place.
--
-- Everything is placed from `Config.Art.scenery` and a fixed seed, so every server and every test builds the same
-- valley. Positions are in world studs, with y up from the baseplate's top.
--
-- Pure Luau: no Roblox types, so Lune tests it.
--
-- State owned: none.
--
-- Usage:
--     for _, piece in Scenery.pieces(Config.Art, Config.Plots) do
--         Builder.box(piece, CFrame.identity, folder)
--     end

local FactoryLayout = require("./FactoryLayout")
local Horizon = require("./Horizon")
local Meadow = require("./Meadow")
local PlotLayout = require("./PlotLayout")
local Rng = require("./Rng")
local Types = require("../Types/Config")

type Box = FactoryLayout.Box

-- Proportions of the models, as shares of a tree's height or a rock's size. Sizes themselves are in `Config.Art`.
local TRUNK_HEIGHT = 0.45 -- const: share of a tree's height that is bare trunk
local TRUNK_WIDTH = 0.1 -- const: share of a tree's height that is the trunk's width
local CROWN_LOW = 0.55 -- const: share of a tree's height that is the lower crown's width
local CROWN_HIGH = 0.38 -- const: share of a tree's height that is the upper crown's width
local CROWN_LOW_AT = 0.6 -- const: share of a tree's height at the lower crown's centre
local CROWN_HIGH_AT = 0.85 -- const: share of a tree's height at the upper crown's centre
local SQUASH_MIN = 0.5 -- const: a rock is at least this share of its size in each other direction
local SINK = 0.3 -- const: share of a rock's height buried, so it sits in the ground and never floats
local FULL_TURN = 360 -- const: degrees in a turn
local RIGHT_ANGLE = 90 -- const: degrees in a right angle, to stand a cylinder upright
-- Rocks lean at most this far either way, so they look tumbled but never stand on a point.
local MAX_LEAN = 22.5 -- const: degrees, an eighth of a half turn; an art fact
-- Each scattered thing gets this many tries at a clear spot before it is left out, so a crowded config cannot loop.
local TRIES = 30 -- const: tries per scattered thing; enough for the default valley, which is mostly empty

local Scenery = {}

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
	made.rz = RIGHT_ANGLE
	return made
end

local function between(rng: Rng.Generator, range: Types.Range): number
	return range.min + (range.max - range.min) * rng:nextNumber()
end

-- Distance from a point to the segment from (ax, az) to (bx, bz).
local function toSegment(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	local lengthSquared = dx * dx + dz * dz
	local t = if lengthSquared == 0 then 0 else math.clamp(((px - ax) * dx + (pz - az) * dz) / lengthSquared, 0, 1)
	local cx, cz = ax + dx * t - px, az + dz * t - pz
	return math.sqrt(cx * cx + cz * cz)
end

type Path = { ax: number, az: number, bx: number, bz: number }

-- Where each path runs: from inside the plaza's edge to just under the plot's front edge.
local function paths(art: Types.Art, plots: Types.Plots, slots: { PlotLayout.Slot }): { Path }
	local scenery = art.scenery
	local list: { Path } = {}
	for _, slot in slots do
		local radius = math.sqrt(slot.x * slot.x + slot.z * slot.z)
		local ux, uz = if radius == 0 then 1 else slot.x / radius, if radius == 0 then 0 else slot.z / radius
		local from = scenery.plazaRadius - scenery.pathWidth / 2
		local to = radius - plots.baseSize / 2 + scenery.pathWidth / 2
		table.insert(list, { ax = ux * from, az = uz * from, bx = ux * to, bz = uz * to })
	end
	return list
end

-- Whether a scattered thing of the given radius may stand at (x, z): off the plaza, the paths and every plot.
local function clear(
	x: number,
	z: number,
	radius: number,
	art: Types.Art,
	plots: Types.Plots,
	slots: { PlotLayout.Slot },
	pathList: { Path }
): boolean
	local scenery = art.scenery
	local margin = radius + scenery.clearance
	if math.sqrt(x * x + z * z) < scenery.plazaRadius + margin then
		return false
	end
	for _, path in pathList do
		if toSegment(x, z, path.ax, path.az, path.bx, path.bz) < scenery.pathWidth / 2 + margin then
			return false
		end
	end
	local half = plots.baseSize / 2 + margin
	for _, slot in slots do
		-- Into the plot's own frame, where its base is a square round the origin.
		local wx, wz = x - slot.x, z - slot.z
		local cos, sin = math.cos(slot.yaw), math.sin(slot.yaw)
		local lx, lz = cos * wx - sin * wz, sin * wx + cos * wz
		if math.abs(lx) < half and math.abs(lz) < half then
			return false
		end
	end
	return true
end

-- A clear spot in the ring between `innerRadius` and `outerRadius`, or nil after `TRIES` misses.
local function spot(
	rng: Rng.Generator,
	radius: number,
	art: Types.Art,
	plots: Types.Plots,
	slots: { PlotLayout.Slot },
	pathList: { Path }
): (number?, number?)
	local scenery = art.scenery
	for _ = 1, TRIES do
		local angle = rng:nextNumber() * 2 * math.pi
		local distance = between(rng, { min = scenery.innerRadius, max = scenery.outerRadius })
		local x, z = math.cos(angle) * distance, math.sin(angle) * distance
		if clear(x, z, radius, art, plots, slots, pathList) then
			return x, z
		end
	end
	return nil, nil
end

local function tree(boxes: { Box }, index: number, x: number, z: number, height: number, art: Types.Art, leaves: string)
	local colors = art.colors
	local base = art.scenery.groundLift
	local trunk = column(`Trunk{index}`, x, base, z, height * TRUNK_WIDTH, height * TRUNK_HEIGHT, colors.trunk)
	trunk.material = "Wood"
	table.insert(boxes, trunk)
	for layer = 1, 2 do
		local size = height * (if layer == 1 then CROWN_LOW else CROWN_HIGH)
		local crown = piece(
			`Crown{index}{layer}`,
			x,
			base + height * (if layer == 1 then CROWN_LOW_AT else CROWN_HIGH_AT),
			z,
			size,
			size,
			size,
			leaves
		)
		crown.shape = "Ball"
		crown.material = "Grass"
		crown.solid = false
		table.insert(boxes, crown)
	end
end

-- A rock: a block squashed and turned at random, sunk a little into the ground.
local function rock(rng: Rng.Generator, name: string, x: number, z: number, size: number, art: Types.Art): Box
	local sx = size * (SQUASH_MIN + (1 - SQUASH_MIN) * rng:nextNumber())
	local sy = size * (SQUASH_MIN + (1 - SQUASH_MIN) * rng:nextNumber())
	local made =
		piece(name, x, art.scenery.groundLift + sy * (1 / 2 - SINK), z, sx, sy, size, rng:pick(art.colors.rock))
	made.material = "Slate"
	made.ry = rng:nextNumber() * FULL_TURN
	made.rx = (rng:nextNumber() * 2 - 1) * MAX_LEAN
	made.rz = (rng:nextNumber() * 2 - 1) * MAX_LEAN
	return made
end

--[[
	Every part of the valley.
	@param art the art config, for what goes where and how it looks
	@param plots the plot config, for where the plots are, so nothing is placed on one
	@return the parts, in world studs; the same list every call
]]
function Scenery.pieces(art: Types.Art, plots: Types.Plots): { Box }
	local scenery = art.scenery
	local colors = art.colors
	local slots = PlotLayout.ring(plots.count, plots.ringRadius)
	local pathList = paths(art, plots, slots)
	local boxes: { Box } = {}

	-- The valley floor's top stands `groundLift` above the baseplate's.
	local ground = piece(
		"Ground",
		0,
		scenery.groundLift - scenery.pavingThickness / 2,
		0,
		scenery.groundSize,
		scenery.pavingThickness,
		scenery.groundSize,
		colors.ground
	)
	ground.material = "Grass"
	table.insert(boxes, ground)
	local plaza =
		column("Plaza", 0, scenery.groundLift, 0, scenery.plazaRadius * 2, scenery.pavingThickness, colors.plaza)
	plaza.material = "Cobblestone"
	table.insert(boxes, plaza)

	for index, path in pathList do
		local dx, dz = path.bx - path.ax, path.bz - path.az
		local length = math.sqrt(dx * dx + dz * dz)
		local made = piece(
			`Path{index}`,
			(path.ax + path.bx) / 2,
			scenery.groundLift + scenery.pavingThickness / 2 / 2,
			(path.az + path.bz) / 2,
			scenery.pathWidth,
			scenery.pavingThickness / 2,
			length,
			colors.path
		)
		made.material = "Pebble"
		-- Turning by this angle about y points a part's own z along the path.
		made.ry = math.deg(math.atan2(dx, dz))
		table.insert(boxes, made)
		-- Lamps alternate sides, spaced evenly between the plaza and the plot.
		local ux, uz = dx / length, dz / length
		for lamp = 1, scenery.lampsPerPath do
			local along = length * lamp / (scenery.lampsPerPath + 1)
			local side = (if lamp % 2 == 1 then 1 else -1) * (scenery.pathWidth / 2 + scenery.lampSize)
			local lx = path.ax + ux * along - uz * side
			local lz = path.az + uz * along + ux * side
			local post = column(
				`LampPost{index}{lamp}`,
				lx,
				scenery.groundLift,
				lz,
				scenery.lampSize / 2,
				scenery.lampHeight,
				colors.frame
			)
			post.material = "Metal"
			table.insert(boxes, post)
			local globe = piece(
				`Lamp{index}{lamp}`,
				lx,
				scenery.groundLift + scenery.lampHeight + scenery.lampSize / 2,
				lz,
				scenery.lampSize,
				scenery.lampSize,
				scenery.lampSize,
				colors.lamp
			)
			globe.shape = "Ball"
			globe.material = "Neon"
			globe.solid = false
			globe.lightRange = scenery.lampRange
			globe.lightBrightness = scenery.lampBrightness
			table.insert(boxes, globe)
		end
	end

	local rng = Rng.new(scenery.seed, "Scenery")
	for index = 1, scenery.trees do
		local height = between(rng, scenery.treeHeight)
		local x, z = spot(rng, height * CROWN_LOW / 2, art, plots, slots, pathList)
		if x and z then
			tree(boxes, index, x, z, height, art, rng:pick(colors.leaves))
		end
	end
	for index = 1, scenery.rocks do
		local size = between(rng, scenery.rockSize)
		local x, z = spot(rng, size / 2, art, plots, slots, pathList)
		if x and z then
			table.insert(boxes, rock(rng, `Rock{index}`, x, z, size, art))
		end
	end
	local function isClear(x: number, z: number, radius: number): boolean
		return clear(x, z, radius, art, plots, slots, pathList)
	end
	for _, growing in Meadow.pieces(art, isClear) do
		table.insert(boxes, growing)
	end
	for _, hillOrPeak in Horizon.pieces(art) do
		table.insert(boxes, hillOrPeak)
	end
	return boxes
end

export type Terrain = { grass: Box, clearings: { Box } }

--[[
	Where the terrain grass goes (ADR 0027): one slab of it over the whole valley, and the places to clear it from again,
	so no blade pokes through a plot, a path or the plaza. A clearing is a block, or for the plaza an upright cylinder
	(`shape` "Cylinder", its axis along its own x and stood up by `rz`). All are in world studs.
	@param art the art config
	@param plots the plot config, for where the plots are
	@return the grass slab and the clearings
]]
function Scenery.terrain(art: Types.Art, plots: Types.Plots): Terrain
	local scenery = art.scenery
	local top = scenery.groundLift + scenery.terrainLift
	local depth = scenery.terrainDepth
	local margin = scenery.terrainMargin
	-- Clearings reach well above the grass's top and below its bottom, so they take every voxel in their footprint.
	local tall = 4 * depth -- const: a clearing's height as a multiple of the grass's depth; anything over 2 works
	local slots = PlotLayout.ring(plots.count, plots.ringRadius)
	local clearings: { Box } = {}
	for _, slot in slots do
		local plot = piece(
			`Plot{slot.index}`,
			slot.x,
			top,
			slot.z,
			plots.baseSize + 2 * margin,
			tall,
			plots.baseSize + 2 * margin,
			art.colors.ground
		)
		plot.ry = math.deg(slot.yaw)
		table.insert(clearings, plot)
	end
	for index, path in paths(art, plots, slots) do
		local dx, dz = path.bx - path.ax, path.bz - path.az
		local made = piece(
			`Path{index}`,
			(path.ax + path.bx) / 2,
			top,
			(path.az + path.bz) / 2,
			scenery.pathWidth + 2 * margin,
			tall,
			math.sqrt(dx * dx + dz * dz),
			art.colors.ground
		)
		made.ry = math.deg(math.atan2(dx, dz))
		table.insert(clearings, made)
	end
	table.insert(
		clearings,
		column("Plaza", 0, top - tall / 2, 0, 2 * (scenery.plazaRadius + margin), tall, art.colors.ground)
	)
	local grass =
		piece("Grass", 0, top - depth / 2, 0, scenery.groundSize, depth, scenery.groundSize, art.colors.ground)
	grass.material = "Grass"
	return { grass = grass, clearings = clearings }
end

--[[
	Checks the scenery rules that span several fields, which a per-field range cannot.
	@param art the art config
	@return one readable line per problem, empty when the valley can be built
]]
function Scenery.problems(art: Types.Art): { string }
	local problems: { string } = {}
	local scenery = art.scenery
	for _, name in { "treeHeight", "rockSize" } do
		local range: Types.Range = (scenery :: any)[name]
		if range.min > range.max then
			table.insert(problems, `Art.scenery.{name}: min must not be above max, got {range.min} and {range.max}`)
		end
	end
	if not (scenery.plazaRadius < scenery.innerRadius and scenery.innerRadius < scenery.outerRadius) then
		table.insert(problems, "Art.scenery: plazaRadius, innerRadius and outerRadius must grow in that order")
	end
	for _, name in { "leaves", "rock" } do
		if #(art.colors :: any)[name] == 0 then
			table.insert(problems, `Art.colors.{name}: needs at least one colour`)
		end
	end
	for _, problem in Meadow.problems(art) do
		table.insert(problems, problem)
	end
	for _, problem in Horizon.problems(art) do
		table.insert(problems, problem)
	end
	if art.items.refinedAfter > art.items.polishedAfter then
		table.insert(problems, "Art.items: refinedAfter must not be above polishedAfter")
	end
	return problems
end

return Scenery
