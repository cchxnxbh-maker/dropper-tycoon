--!strict
-- TowerArt: the look of the parkour tower in the middle of the map (art pass 2, ADR 0034). A brick chimney stands in
-- the middle of the spiral, ringed with yellow steel bands, with a glowing beacon on top that shows from every plot.
-- The platforms climb through the ore colours from coal to diamond; the first is green and the finish is gold, with a
-- glowing rim and a flag. Each platform has a dark edge under it.
--
-- Where the platforms are is `Logic/ParkourLayout`'s, and nothing here moves them: a climb is as hard as before. The
-- chimney keeps well clear of the platforms (`problems`), and nothing but the platforms and the chimney is solid.
--
-- Pure Luau: no Roblox types, so Lune tests it. Positions are in world studs, y up from the ground.
--
-- State owned: none.
--
-- Usage:
--     for _, piece in TowerArt.pieces(Config.Bonus.parkour, Config.Art) do
--         Pieces.make(piece, CFrame.identity, model)
--     end

local FactoryLayout = require("./FactoryLayout")
local ParkourLayout = require("./ParkourLayout")
local Types = require("../Types/Config")

type Box = FactoryLayout.Box
type Parkour = typeof(({} :: Types.Bonus).parkour)
type Look = typeof(({} :: Types.Art).tower)

local QUARTER_TURN = 90 -- const: degrees; stands a cylinder (whose axis is its own x) upright
-- The flag's pole and cloth are thin; the pole stands this far in from the finish's outer edge.
local POLE_WIDTH = 0.4 -- const: an art fact; reads as a pole
local CLOTH_THICKNESS = 0.2 -- const: an art fact; reads as cloth
local POLE_INSET = 1 -- const: keeps the pole on the platform
-- Room a falling character needs between the chimney and the platforms' inner edges.
local FALL_ROOM = 3 -- const: a default character's width plus a margin

local TowerArt = {}

local function upright(name: string, x: number, y: number, z: number, height: number, width: number, color: string): Box
	return {
		name = name,
		x = x,
		y = y,
		z = z,
		sx = height,
		sy = width,
		sz = width,
		rz = QUARTER_TURN,
		shape = "Cylinder",
		color = color,
		material = "Metal",
		solid = false,
	}
end

local function flat(
	name: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string
): Box
	return { name = name, x = x, y = y, z = z, sx = sx, sy = sy, sz = sz, color = color, solid = false }
end

--[[
	The colour of platform `index` of `count`: its share of the climb picks from the list, bottom to top.
	@param colors the theme's platform colours, at least one
	@param index the platform, from 1
	@param count how many platforms the course has
	@return the colour
]]
function TowerArt.platformColor(colors: { string }, index: number, count: number): string
	local band = math.clamp(math.ceil(index / count * #colors), 1, #colors)
	return colors[band]
end

-- The glowing rim round the finish and the flag on its outer corner, away from the chimney.
local function finishDressing(pieces: { Box }, parkour: Parkour, look: Look, finish: Box)
	local top = finish.y + finish.sy / 2
	local out = finish.sx / 2 + look.rimWidth / 2
	local long = finish.sx + 2 * look.rimWidth
	local y = top - look.rimHeight / 2
	for _, side in { -1, 1 } do
		local alongX =
			flat(`Rim{side}Z`, finish.x, y, finish.z + side * out, long, look.rimHeight, look.rimWidth, look.rimColor)
		local alongZ = flat(
			`Rim{side}X`,
			finish.x + side * out,
			y,
			finish.z,
			look.rimWidth,
			look.rimHeight,
			finish.sz,
			look.rimColor
		)
		for _, rim in { alongX, alongZ } do
			rim.material = "Neon"
			table.insert(pieces, rim)
		end
	end
	-- Outward from the chimney, so the flag stands where nobody climbs past it.
	local dx, dz = finish.x - parkour.centre.x, finish.z - parkour.centre.z
	local length = math.sqrt(dx * dx + dz * dz)
	if length > 0 then
		dx, dz = dx / length, dz / length
	else
		dx, dz = 1, 0
	end
	local reach = finish.sx / 2 - POLE_INSET
	local poleX, poleZ = finish.x + dx * reach, finish.z + dz * reach
	table.insert(
		pieces,
		upright("FlagPole", poleX, top + look.flagHeight / 2, poleZ, look.flagHeight, POLE_WIDTH, look.rimColor)
	)
	-- The cloth hangs sideways from the pole's top, across the outward direction.
	local px, pz = -dz, dx
	local cloth = flat(
		"Flag",
		poleX + px * look.flagWidth / 2,
		top + look.flagHeight - look.flagDepth / 2,
		poleZ + pz * look.flagWidth / 2,
		look.flagWidth,
		look.flagDepth,
		CLOTH_THICKNESS,
		look.flagColor
	)
	-- Turning about y by this angle points the cloth's own x along (px, pz).
	cloth.ry = math.deg(math.atan2(-pz, px))
	cloth.material = "Fabric"
	table.insert(pieces, cloth)
end

-- The brick chimney with its plinth, bands and beacon.
local function chimney(pieces: { Box }, parkour: Parkour, art: Types.Art, finishTop: number)
	local look = art.tower
	local cx, cz = parkour.centre.x, parkour.centre.z
	local height = finishTop + look.columnOverhang
	local width = 2 * look.columnRadius
	local column = upright("Chimney", cx, height / 2, cz, height, width, art.colors.brick)
	column.material = "Brick"
	column.solid = nil
	table.insert(pieces, column)
	table.insert(
		pieces,
		upright(
			"Plinth",
			cx,
			look.plinthHeight / 2,
			cz,
			look.plinthHeight,
			width + 2 * look.plinthWidth,
			art.colors.frame
		)
	)
	local band = 1
	while band * look.bandEvery < height do
		table.insert(
			pieces,
			upright(
				`Band{band}`,
				cx,
				band * look.bandEvery,
				cz,
				look.bandHeight,
				width + 2 * look.bandWidth,
				art.colors.trim
			)
		)
		band += 1
	end
	local beacon = flat(
		"Beacon",
		cx,
		height + look.beaconSize / 2,
		cz,
		look.beaconSize,
		look.beaconSize,
		look.beaconSize,
		look.beaconColor
	)
	beacon.shape = "Ball"
	beacon.material = "Neon"
	beacon.lightRange = look.beaconRange
	beacon.lightBrightness = look.beaconBrightness
	table.insert(pieces, beacon)
end

--[[
	Every piece of the tower. The platforms keep the names and places `ParkourLayout.platforms` gives them, and stay
	solid; the last is named "Finish".
	@param parkour `Bonus.parkour` from config
	@param art the theme
	@return the pieces, in world studs
]]
function TowerArt.pieces(parkour: Parkour, art: Types.Art): { Box }
	local look = art.tower
	local pieces: { Box } = {}
	local platforms = ParkourLayout.platforms(parkour)
	local finishTop = 0
	for index, platform in platforms do
		local last = index == #platforms
		local color = if index == 1
			then look.start
			elseif last then look.finish
			else TowerArt.platformColor(look.platformColors, index, #platforms)
		local top: Box = {
			name = platform.name,
			x = platform.x,
			y = platform.y,
			z = platform.z,
			sx = platform.sx,
			sy = platform.sy,
			sz = platform.sz,
			color = color,
			material = if last then look.finishMaterial else look.platformMaterial,
		}
		table.insert(pieces, top)
		local edge = flat(
			`{platform.name}Edge`,
			platform.x,
			platform.y - platform.sy / 2 - look.edgeThickness / 2,
			platform.z,
			platform.sx + 2 * look.edgeWidth,
			look.edgeThickness,
			platform.sz + 2 * look.edgeWidth,
			art.colors.frame
		)
		edge.material = "Metal"
		table.insert(pieces, edge)
		if last then
			finishTop = platform.y + platform.sy / 2
			finishDressing(pieces, parkour, look, top)
		end
	end
	chimney(pieces, parkour, art, finishTop)
	return pieces
end

--[[
	Tower values that cannot work with the course.
	@param parkour `Bonus.parkour` from config
	@param art the theme
	@return one readable line per problem, empty when they fit
]]
function TowerArt.problems(parkour: Parkour, art: Types.Art): { string }
	local problems: { string } = {}
	local look = art.tower
	if #look.platformColors == 0 then
		table.insert(problems, "Art.tower.platformColors: needs at least one colour")
	end
	local widest = look.columnRadius + math.max(look.plinthWidth, look.bandWidth)
	local inner = parkour.radius - math.max(parkour.platformSize, parkour.finishSize) / 2
	if widest + FALL_ROOM > inner then
		table.insert(
			problems,
			`Art.tower.columnRadius: the chimney must stay {FALL_ROOM} studs inside the platforms, or it gets in the climb`
		)
	end
	return problems
end

return TowerArt
