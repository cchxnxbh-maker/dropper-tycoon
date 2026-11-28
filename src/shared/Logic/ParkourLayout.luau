--!strict
-- ParkourLayout: where the platforms of the parkour course go, and whether the course from config can be climbed and
-- fits between the plots (ADR 0024).
--
-- The course is a spiral of platforms around `Bonus.parkour.centre`, each a little higher than the one before. The
-- last one is bigger and holds the finish. Positions are in world studs, y up from the ground.
--
-- Pure Luau: no Roblox types, so Lune tests it.
--
-- State owned: none.
--
-- Usage:
--     for _, box in ParkourLayout.platforms(Config.Bonus.parkour) do
--         makePart(box.name, box.sx, box.sy, box.sz, CFrame.new(box.x, box.y, box.z), box.color)
--     end

local Types = require("../Types/Config")

type Parkour = typeof(({} :: Types.Bonus).parkour)

export type Box = {
	name: string,
	-- Centre of the box.
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: string,
}

-- How far a default Roblox character can jump: about 7 studs up, and about 10 studs across a gap while rising a
-- little. Platforms further apart than this could not be climbed.
local JUMP_UP = 6 -- const: a default character's jump height, less a margin
local JUMP_ACROSS = 10 -- const: a default character's running jump across a gap, less a margin
-- Room above a platform for a character to stand, when a later turn of the spiral passes over it.
local HEADROOM = 8 -- const: a default character's height plus a margin
-- A character standing on a platform is about this far out past its edge at most, and its root part stands about 3
-- studs above the ground, so below the first platform's top plus this it is on the ground.
local START_MARGIN = 1 -- const: how far past the first platform's edge still counts as on it
local GROUND_MARGIN = 2 -- const: a standing character's root height, less a margin

local ParkourLayout = {}

-- Where platform `index` (1 to count) stands: x and z of its centre, and the height of its top.
local function spot(parkour: Parkour, index: number): (number, number, number)
	local angle = math.rad((index - 1) * parkour.angleStep)
	local x = parkour.centre.x + parkour.radius * math.cos(angle)
	local z = parkour.centre.z + parkour.radius * math.sin(angle)
	return x, z, parkour.firstHeight + (index - 1) * parkour.rise
end

--[[
	Every platform of the course, from the bottom up. The last is the finish platform.
	@param parkour `Bonus.parkour` from config
	@return the boxes, in climbing order
]]
function ParkourLayout.platforms(parkour: Parkour): { Box }
	local boxes: { Box } = {}
	for index = 1, parkour.count do
		local x, z, top = spot(parkour, index)
		local last = index == parkour.count
		local size = if last then parkour.finishSize else parkour.platformSize
		local thickness = parkour.platformThickness
		table.insert(boxes, {
			name = if last then "Finish" else `Platform{index}`,
			x = x,
			y = top - thickness / 2,
			z = z,
			sx = size,
			sy = thickness,
			sz = size,
			color = if last then parkour.colors.finish else parkour.colors.platform,
		})
	end
	return boxes
end

--[[
	The point a character stands on to claim the reward: the top centre of the finish platform.
	@param parkour `Bonus.parkour` from config
	@return x, y and z in world studs
]]
function ParkourLayout.finish(parkour: Parkour): (number, number, number)
	local x, z, top = spot(parkour, parkour.count)
	return x, top, z
end

--[[
	Where a character is on the course, for the climb timer (ADR 0025). Standing on the first platform starts the timer
	again; dropping to the ground stops it.
	@param parkour `Bonus.parkour` from config
	@param x the character's root part, in world studs
	@param y its height
	@param z
	@return "start" on the first platform, "ground" when near the ground, otherwise "course"
]]
function ParkourLayout.where(parkour: Parkour, x: number, y: number, z: number): "start" | "ground" | "course"
	local startX, startZ, top = spot(parkour, 1)
	local half = parkour.platformSize / 2 + START_MARGIN
	if math.abs(x - startX) <= half and math.abs(z - startZ) <= half and y >= top and y <= top + HEADROOM then
		return "start"
	elseif y < parkour.firstHeight + GROUND_MARGIN then
		return "ground"
	end
	return "course"
end

--[[
	Checks that the course can be climbed with a default character and stands clear of the plots.
	@param bonus the bonus config
	@param plots the plot config
	@return one readable line per problem, empty when it fits
]]
function ParkourLayout.problems(bonus: Types.Bonus, plots: Types.Plots): { string }
	local problems: { string } = {}
	local parkour = bonus.parkour
	if parkour.rise > JUMP_UP then
		table.insert(problems, `Bonus.parkour.rise: at most {JUMP_UP} studs, or the next platform cannot be reached`)
	end
	local chord = 2 * parkour.radius * math.sin(math.rad(parkour.angleStep) / 2)
	local gap = chord - (parkour.platformSize + math.max(parkour.platformSize, parkour.finishSize)) / 2
	if gap > JUMP_ACROSS then
		table.insert(
			problems,
			`Bonus.parkour: platforms are {math.round(gap)} studs apart, more than a jump ({JUMP_ACROSS})`
		)
	end
	local perTurn = 360 / parkour.angleStep -- const: degrees in a full turn
	if parkour.count > perTurn and perTurn * parkour.rise < HEADROOM then
		table.insert(problems, `Bonus.parkour: each turn of the spiral must climb at least {HEADROOM} studs`)
	end
	-- The plots' nearest corners: a square plot's corner reaches half its diagonal from its centre.
	local clear = plots.ringRadius - plots.baseSize * math.sqrt(2) / 2
	local reach = math.abs(parkour.centre.x) + math.abs(parkour.centre.z) + parkour.radius + parkour.finishSize
	if reach > clear then
		table.insert(problems, "Bonus.parkour: the course must stand inside the ring of plots")
	end
	return problems
end

return ParkourLayout
