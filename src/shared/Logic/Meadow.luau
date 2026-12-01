--!strict
-- Meadow: what grows on the valley's grass (ADR 0027), so the ground between the plots is a meadow instead of one flat
-- green. Patches of other greens lie on the grass, tufts of taller grass stand in clumps, and clusters of small
-- flowers dot it. None of it is gameplay, and none of it is solid.
--
-- Patches lie flat just above the grass and below every path, plaza and plot, so they may go anywhere. Tufts and
-- flowers stand up, so they go only where `isClear` allows (off the plots, paths and plaza). Everything is placed from
-- `Config.Art.meadow` and its fixed seed, so every server and test grows the same meadow. Positions are in world studs,
-- with y up from the baseplate's top.
--
-- Pure Luau: no Roblox types, so Lune tests it.
--
-- State owned: none.
--
-- Usage:
--     for _, piece in Meadow.pieces(Config.Art, function(x, z, radius) return true end) do
--         Builder.box(piece, CFrame.identity, folder)
--     end

local FactoryLayout = require("./FactoryLayout")
local Rng = require("./Rng")
local Types = require("../Types/Config")

type Box = FactoryLayout.Box

export type IsClear = (x: number, z: number, radius: number) -> boolean

local DISCS = 3 -- const: overlapping discs in one patch, so its edge is lumpy rather than round
-- Each disc lies this much higher than the last, so overlapping greens never flicker.
local LIFT_STEP = 0.01 -- const: an art fact; far too thin to see as a step
local LIFT_LEVELS = 7 -- const: distinct heights a disc can take; their top stays under the paths' top
local BLADES = 3 -- const: blades in one tuft
local BLADE_WIDTH = 0.25 -- const: share of a tuft's height that is a blade's width
local MAX_LEAN = 20 -- const: degrees a blade leans out from the tuft's middle; an art fact
local STEM_WIDTH = 0.12 -- const: studs; a flower's stem, thin enough to read as a stem
local FULL_TURN = 360 -- const: degrees in a turn
local RIGHT_ANGLE = 90 -- const: degrees; stands a cylinder (whose axis is its own x) upright
-- Each thing that stands gets this many tries at a clear spot before it is left out, so a crowded config cannot loop.
local TRIES = 20 -- const: tries per tuft or flower cluster

local Meadow = {}

local function between(rng: Rng.Generator, range: Types.Range): number
	return range.min + (range.max - range.min) * rng:nextNumber()
end

-- A point at a random angle, between `spread.min` and `spread.max` from the middle of the map.
local function anywhere(rng: Rng.Generator, spread: Types.Range): (number, number)
	local angle = rng:nextNumber() * 2 * math.pi
	local distance = between(rng, spread)
	return math.cos(angle) * distance, math.sin(angle) * distance
end

local function clearSpot(rng: Rng.Generator, spread: Types.Range, radius: number, isClear: IsClear): (number?, number?)
	for _ = 1, TRIES do
		local x, z = anywhere(rng, spread)
		if isClear(x, z, radius) then
			return x, z
		end
	end
	return nil, nil
end

local function flat(name: string, x: number, y: number, z: number, size: number, thickness: number, color: string): Box
	-- A cylinder lies along its own x; turned a quarter about z, it stands up, so this one lies flat as a disc.
	return {
		name = name,
		x = x,
		y = y,
		z = z,
		sx = thickness,
		sy = size,
		sz = size,
		color = color,
		shape = "Cylinder",
		rz = RIGHT_ANGLE,
		solid = false,
	}
end

local function patches(boxes: { Box }, rng: Rng.Generator, meadow: any, ground: number)
	local thickness = LIFT_STEP
	for index = 1, meadow.patches do
		local x, z = anywhere(rng, meadow.spread)
		local size = between(rng, meadow.patchSize)
		local color = rng:pick(meadow.patchColors)
		local material = rng:pick(meadow.patchMaterials)
		for disc = 1, DISCS do
			local level = (index * DISCS + disc) % LIFT_LEVELS + 1
			-- The first disc sits in the middle; the others lean out from it, a little smaller.
			local angle = rng:nextNumber() * 2 * math.pi
			local off = if disc == 1 then 0 else size / DISCS
			local made = flat(
				`Patch{index}_{disc}`,
				x + math.cos(angle) * off,
				ground + level * LIFT_STEP - thickness / 2,
				z + math.sin(angle) * off,
				if disc == 1 then size else size * (1 / 2 + rng:nextNumber() / 2),
				thickness,
				color
			)
			made.material = material
			table.insert(boxes, made)
		end
	end
end

local function tufts(boxes: { Box }, rng: Rng.Generator, meadow: any, ground: number, isClear: IsClear)
	for index = 1, meadow.tufts do
		local height = between(rng, meadow.tuftHeight)
		local x, z = clearSpot(rng, meadow.spread, height, isClear)
		if x and z then
			local color = rng:pick(meadow.tuftColors)
			local width = height * BLADE_WIDTH
			for blade = 1, BLADES do
				local yaw = (blade - 1 + rng:nextNumber() / 2) * FULL_TURN / BLADES
				local lean = MAX_LEAN * (1 / 2 + rng:nextNumber() / 2)
				local made: Box = {
					name = `Tuft{index}_{blade}`,
					x = x,
					y = ground + height / 2,
					z = z,
					sx = width,
					sy = height,
					sz = width / 2,
					color = color,
					material = "Grass",
					-- Turned about y first, then leaned; the order is x, y, z, so the lean goes on x.
					rx = lean,
					ry = yaw,
					solid = false,
				}
				table.insert(boxes, made)
			end
		end
	end
end

local function flowers(boxes: { Box }, rng: Rng.Generator, meadow: any, ground: number, isClear: IsClear)
	local radius = meadow.clusterRadius
	for index = 1, meadow.flowerClusters do
		local x, z = clearSpot(rng, meadow.spread, radius, isClear)
		if x and z then
			local color = rng:pick(meadow.flowerColors)
			for flower = 1, meadow.flowersPerCluster do
				local angle = rng:nextNumber() * 2 * math.pi
				local away = rng:nextNumber() * radius
				local fx, fz = x + math.cos(angle) * away, z + math.sin(angle) * away
				local tall = meadow.flowerHeight * (1 / 2 + rng:nextNumber() / 2)
				local stem: Box = {
					name = `Stem{index}_{flower}`,
					x = fx,
					y = ground + tall / 2,
					z = fz,
					sx = STEM_WIDTH,
					sy = tall,
					sz = STEM_WIDTH,
					color = meadow.tuftColors[1],
					material = "Grass",
					solid = false,
				}
				table.insert(boxes, stem)
				local size = meadow.flowerSize
				local head: Box = {
					name = `Flower{index}_{flower}`,
					x = fx,
					y = ground + tall,
					z = fz,
					sx = size,
					sy = size,
					sz = size,
					color = color,
					shape = "Ball",
					material = "SmoothPlastic",
					solid = false,
				}
				table.insert(boxes, head)
			end
		end
	end
end

--[[
	Every part of the meadow: patches, tufts and flowers.
	@param art the art config
	@param isClear whether a thing of the given radius may stand at (x, z); patches lie flat and ignore it
	@return the parts, in world studs; the same list every call for the same `isClear`
]]
function Meadow.pieces(art: Types.Art, isClear: IsClear): { Box }
	local meadow = art.meadow
	local ground = art.scenery.groundLift
	local rng = Rng.new(meadow.seed, "Meadow")
	local boxes: { Box } = {}
	patches(boxes, rng, meadow, ground)
	tufts(boxes, rng, meadow, ground, isClear)
	flowers(boxes, rng, meadow, ground, isClear)
	return boxes
end

--[[
	Checks the meadow rules that span several fields.
	@param art the art config
	@return one readable line per problem, empty when the meadow can be grown
]]
function Meadow.problems(art: Types.Art): { string }
	local problems: { string } = {}
	local meadow = art.meadow
	for _, name in { "spread", "patchSize", "tuftHeight" } do
		local range: Types.Range = (meadow :: any)[name]
		if range.min > range.max then
			table.insert(problems, `Art.meadow.{name}: min must not be above max, got {range.min} and {range.max}`)
		end
	end
	for _, name in { "patchColors", "patchMaterials", "tuftColors", "flowerColors" } do
		if #(meadow :: any)[name] == 0 then
			table.insert(problems, `Art.meadow.{name}: needs at least one entry`)
		end
	end
	-- The highest disc must stay under the paths' top, or patches would show through them.
	if LIFT_LEVELS * LIFT_STEP >= art.scenery.pavingThickness / 2 then
		table.insert(problems, "Art.scenery.pavingThickness: too thin to cover the meadow's patches")
	end
	return problems
end

return Meadow
