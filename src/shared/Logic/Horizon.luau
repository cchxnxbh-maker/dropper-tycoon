--!strict
-- Horizon: what lies beyond the valley (ADR 0027). Green hills round its rim and a ring of low-poly mountains with
-- snowy ridges, so the view from every plot ends in a landscape instead of empty haze. None of it is gameplay.
--
-- A mountain is a rounded dome (an ellipsoid, half buried), longer along the range than across it, with a snow cap
-- over its top and a lower shoulder beside it. A hill is a ball of grass, mostly buried. Everything is placed
-- from `Config.Art.horizon` and its fixed seed, so every server and test builds the same horizon. Positions are in
-- world studs, with y up from the baseplate's top.
--
-- Pure Luau: no Roblox types, so Lune tests it.
--
-- State owned: none.
--
-- Usage:
--     for _, piece in Horizon.pieces(Config.Art) do
--         Builder.box(piece, CFrame.identity, folder)
--     end

local FactoryLayout = require("./FactoryLayout")
local Rng = require("./Rng")
local Types = require("../Types/Config")

type Box = FactoryLayout.Box

local FULL_TURN = 360 -- const: degrees in a turn
-- How far a ridge may turn from facing the valley, and a shoulder from its mountain, in degrees either way.
local RIDGE_WOBBLE = FULL_TURN / 8 -- const: an art fact; still shows the long side to the valley
local SHOULDER_WOBBLE = FULL_TURN / 16 -- const: an art fact; a slight turn, so it is not a copy
-- A mountain's foot sits this share of its height below the ground, so no edge of it floats.
local MOUNTAIN_SINK = 0.08 -- const: an art fact; enough to hide the base on uneven views
-- The snow stands this share of the mountain's height proud of the rock, and its rim this much wider, so the rock never
-- shows through it.
local SNOW_LIFT = 0.015 -- const: an art fact; small enough to look like a skin of snow
local SNOW_WIDEN = 1.04 -- const: an art fact; just wide enough to cover the rock at the rim
-- A shoulder is this share of its mountain's size, and sits off along the ridge.
local SHOULDER_SCALE = 0.6 -- const: an art fact; a lower peak beside the main one

local Horizon = {}

local function between(rng: Rng.Generator, range: Types.Range): number
	return range.min + (range.max - range.min) * rng:nextNumber()
end

-- A dome: an ellipsoid whose centre sits at `bottom`, so only its upper half shows. `width` runs along the range,
-- `depth` across it, and `height` is how far its top stands above `bottom`. Turned `yaw` degrees about y.
local function dome(
	name: string,
	x: number,
	z: number,
	bottom: number,
	width: number,
	height: number,
	depth: number,
	yaw: number,
	color: string,
	material: string
): Box
	return {
		name = name,
		x = x,
		y = bottom,
		z = z,
		sx = width,
		sy = 2 * height,
		sz = depth,
		color = color,
		shape = "Ellipsoid",
		material = material,
		ry = yaw,
		solid = false,
	}
end

local function mountain(boxes: { Box }, rng: Rng.Generator, index: number, horizon: any, groundLift: number)
	local angle = (index - 1 + rng:nextNumber() / 2) * 2 * math.pi / math.max(1, horizon.mountains)
	local distance = between(rng, horizon.mountainRadius)
	local x, z = math.cos(angle) * distance, math.sin(angle) * distance
	local size = between(rng, horizon.mountainSize)
	local height = size * horizon.mountainHeight
	local length = size * between(rng, horizon.mountainLength)
	-- Ranges run roughly round the ring, so each one shows its long side to the valley.
	local yaw = math.deg(angle) + (rng:nextNumber() - 1 / 2) * 2 * RIDGE_WOBBLE
	local colors = horizon.colors
	local bottom = groundLift - height * MOUNTAIN_SINK
	table.insert(
		boxes,
		dome(`Mountain{index}`, x, z, bottom, length, height, size, yaw, rng:pick(colors.mountain), "Rock")
	)

	-- Snow: a cap over the top `snowShare` of the dome. Its rim matches the dome's width at that height (a little
	-- wider, so the rock never shows through), and its top stands just above the dome's.
	local snow = horizon.snowShare
	local rim = math.sqrt(1 - (1 - snow) ^ 2) * SNOW_WIDEN
	table.insert(
		boxes,
		dome(
			`Snow{index}`,
			x,
			z,
			bottom + height * (1 - snow),
			length * rim,
			height * (snow + SNOW_LIFT),
			size * rim,
			yaw,
			colors.snow,
			"Snow"
		)
	)

	-- A lower shoulder off one end, turned a little, so the range is not a row of copies.
	local turn = math.rad(yaw)
	local along = (if rng:nextNumber() < 1 / 2 then 1 else -1) * length / 2
	local small = size * SHOULDER_SCALE
	local shoulderHeight = small * horizon.mountainHeight
	table.insert(
		boxes,
		dome(
			`Shoulder{index}`,
			x + math.cos(turn) * along,
			z - math.sin(turn) * along,
			groundLift - shoulderHeight * MOUNTAIN_SINK,
			small * between(rng, horizon.mountainLength),
			shoulderHeight,
			small,
			yaw + (rng:nextNumber() - 1 / 2) * 2 * SHOULDER_WOBBLE,
			rng:pick(colors.mountain),
			"Rock"
		)
	)
end

--[[
	Every part beyond the valley: hills and mountains.
	@param art the art config
	@return the parts, in world studs; the same list every call
]]
function Horizon.pieces(art: Types.Art): { Box }
	local horizon = art.horizon
	local groundLift = art.scenery.groundLift
	local rng = Rng.new(horizon.seed, "Horizon")
	local boxes: { Box } = {}
	for index = 1, horizon.hills do
		local angle = (index - 1 + rng:nextNumber()) * 2 * math.pi / math.max(1, horizon.hills)
		local distance = between(rng, horizon.hillRadius)
		local size = between(rng, horizon.hillSize)
		local hill: Box = {
			name = `Hill{index}`,
			x = math.cos(angle) * distance,
			-- The ball's top stands (1 - hillSink) of its size above the ground.
			y = groundLift + size / 2 - size * horizon.hillSink,
			z = math.sin(angle) * distance,
			sx = size,
			sy = size,
			sz = size,
			color = rng:pick(horizon.colors.hill),
			shape = "Ball",
			material = "Grass",
		}
		table.insert(boxes, hill)
	end
	for index = 1, horizon.mountains do
		mountain(boxes, rng, index, horizon, groundLift)
	end
	return boxes
end

--[[
	Checks the horizon rules that span several fields.
	@param art the art config
	@return one readable line per problem, empty when the horizon can be built
]]
function Horizon.problems(art: Types.Art): { string }
	local problems: { string } = {}
	local horizon = art.horizon
	for _, name in { "hillSize", "hillRadius", "mountainSize", "mountainRadius", "mountainLength" } do
		local range: Types.Range = (horizon :: any)[name]
		if range.min > range.max then
			table.insert(problems, `Art.horizon.{name}: min must not be above max, got {range.min} and {range.max}`)
		end
	end
	if horizon.hillRadius.min <= art.scenery.outerRadius then
		table.insert(problems, "Art.horizon.hillRadius: hills must start beyond Art.scenery.outerRadius")
	end
	for _, name in { "hill", "mountain" } do
		if #(horizon.colors :: any)[name] == 0 then
			table.insert(problems, `Art.horizon.colors.{name}: needs at least one colour`)
		end
	end
	return problems
end

return Horizon
