--!strict
-- Meadow: flowers on the valley's grass (ADR 0027). Clusters of small flowers on stems dot the terrain grass between
-- the plots, so the valley is a meadow and not one flat green. None of it is gameplay, and none of it is solid.
--
-- Flowers go only where `isClear` allows (off the plots, paths and plaza). They are placed from `Config.Art.meadow` and
-- its fixed seed, so every server and test grows the same meadow. Positions are in world studs, with y up from the
-- baseplate's top; flowers stand on the terrain grass, whose top is `scenery.groundLift + scenery.terrainLift`.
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

local STEM_WIDTH = 0.12 -- const: studs; a flower's stem, thin enough to read as a stem
-- Each cluster gets this many tries at a clear spot before it is left out, so a crowded config cannot loop.
local TRIES = 20 -- const: tries per flower cluster

local Meadow = {}

local function between(rng: Rng.Generator, range: Types.Range): number
	return range.min + (range.max - range.min) * rng:nextNumber()
end

local function clearSpot(rng: Rng.Generator, spread: Types.Range, radius: number, isClear: IsClear): (number?, number?)
	for _ = 1, TRIES do
		local angle = rng:nextNumber() * 2 * math.pi
		local distance = between(rng, spread)
		local x, z = math.cos(angle) * distance, math.sin(angle) * distance
		if isClear(x, z, radius) then
			return x, z
		end
	end
	return nil, nil
end

--[[
	Every flower of the meadow, each a stem and a head.
	@param art the art config
	@param isClear whether a thing of the given radius may stand at (x, z)
	@return the parts, in world studs; the same list every call for the same `isClear`
]]
function Meadow.pieces(art: Types.Art, isClear: IsClear): { Box }
	local meadow = art.meadow
	local ground = art.scenery.groundLift + art.scenery.terrainLift
	local rng = Rng.new(meadow.seed, "Meadow")
	local boxes: { Box } = {}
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
					color = meadow.stemColor,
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
	if meadow.spread.min > meadow.spread.max then
		table.insert(
			problems,
			`Art.meadow.spread: min must not be above max, got {meadow.spread.min} and {meadow.spread.max}`
		)
	end
	if #meadow.flowerColors == 0 then
		table.insert(problems, "Art.meadow.flowerColors: needs at least one entry")
	end
	return problems
end

return Meadow
