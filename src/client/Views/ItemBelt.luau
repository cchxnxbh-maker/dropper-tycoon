--!strict
-- ItemBelt: draws the ore items riding one plot's conveyor, from a factory sim (plan section 4.4, ADR 0021, ADR 0027).
-- FactoryViewController keeps one for the player's own plot and one for each plot they visit (ADR 0035).
--
-- Each item is a tilted chunk in its dropper's colour that turns as it rides. It starts as raw ore, turns to shiny
-- metal after `Art.items.refinedAfter` upgraders and is polished after `polishedAfter`, so the line shows its work. A
-- golden item (ADR 0025) is drawn gold, glowing and sparkling. The parts are anchored and never collide, touch or
-- block anything; they are only a picture (ADR 0002). Parts are pooled and only added when more items show than ever
-- before, so drawing allocates nothing once the belt is full.
--
-- State owned: a folder of pooled item parts per belt.
--
-- Usage:
--     local belt = ItemBelt.new(itemsFolder, "Own")
--     ItemBelt.draw(belt, sim, owned, plotPivot, tick, 1)   -- every frame
--     ItemBelt.hide(belt)                                   -- out of sight
--     ItemBelt.destroy(belt)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local FactoryLayout = require(Shared:WaitForChild("Logic"):WaitForChild("FactoryLayout"))
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))

-- How each item stage looks: raw ore, refined, polished, from the theme.
local STAGE_MATERIALS: { Enum.Material } = {}
for _, name in Config.Art.items.materials do
	table.insert(STAGE_MATERIALS, (Enum.Material :: any)[name])
end
-- The tilt that makes a cube read as a chunk of ore rather than a box.
local TILT = CFrame.Angles(math.rad(35), 0, math.rad(45)) -- const: a cube stood on a corner, an art fact
-- A tilted cube reaches this share of its side above its centre, so it is lifted that far to sit on the belt.
local HALF_DIAGONAL = math.sqrt(3) / 2 -- const: half a unit cube's diagonal
-- A look key for a golden item; plain items use positive keys.
local GOLDEN_KEY = -1

local goldenColor = Color3.fromHex(Config.Factory.colors.golden)
local plainColor = Color3.fromHex(Config.Factory.colors.item)

export type Belt = {
	folder: Folder,
	parts: { BasePart },
	sparkles: { Sparkles },
	-- The look each pooled part has now, as a key: which dropper and stage, or golden; 0 for none yet.
	partLook: { number },
	shownCount: number,
	-- Reused every frame, so drawing allocates nothing.
	positions: { number },
	goldenFlags: { boolean },
	sources: { number },
	cframes: { CFrame },
	moving: { BasePart },
	-- The sim the dropper looks below were worked out for, each of its droppers' colour and place on the belt, and
	-- where its upgraders stand, sorted.
	lookSim: FactorySim.Sim?,
	dropperColors: { Color3 },
	dropperAt: { number },
	upgraderAt: { number },
}

local ItemBelt = {}

local function relook(belt: Belt, sim: FactorySim.Sim, owned: { [string]: boolean })
	belt.lookSim = sim
	table.clear(belt.dropperColors)
	table.clear(belt.dropperAt)
	for index, dropper in sim.droppers do
		local accent = Config.Art.accents[dropper.id]
		belt.dropperColors[index] = if accent then Color3.fromHex(accent) else plainColor
		belt.dropperAt[index] = dropper.at
	end
	table.clear(belt.upgraderAt)
	for id in owned do
		local def = Config.Buildables[id]
		if def and def.kind == "Upgrader" and def.params.at then
			table.insert(belt.upgraderAt, def.params.at)
		end
	end
	table.sort(belt.upgraderAt)
	-- Every part takes its look again on this frame.
	table.clear(belt.partLook)
end

-- How many upgraders an item has passed between its dropper and where it is now.
local function passed(belt: Belt, from: number, now: number): number
	local count = 0
	for _, at in belt.upgraderAt do
		if at > now then
			break
		end
		if at > from then
			count += 1
		end
	end
	return count
end

local function newPart(belt: Belt): BasePart
	local part = Instance.new("Part")
	part.Name = "Item"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.one * Config.Factory.itemSize
	part.Color = plainColor
	part.Material = STAGE_MATERIALS[1]
	part.Transparency = 1
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = goldenColor
	sparkle.Enabled = false
	sparkle.Parent = part
	table.insert(belt.sparkles, sparkle)
	part.Parent = belt.folder
	return part
end

-- Gives a pooled part the look of an item from dropper `source` that has passed `upgrades` upgraders.
local function setLook(belt: Belt, index: number, golden: boolean, source: number, upgrades: number)
	local items = Config.Art.items
	local stage = if upgrades >= items.polishedAfter
		then #STAGE_MATERIALS
		elseif upgrades >= items.refinedAfter then math.min(2, #STAGE_MATERIALS)
		else 1
	local key = if golden then GOLDEN_KEY else source * #STAGE_MATERIALS + stage
	if belt.partLook[index] == key then
		return
	end
	belt.partLook[index] = key
	local part = belt.parts[index]
	part.Color = if golden then goldenColor else belt.dropperColors[source] or plainColor
	part.Material = if golden then Enum.Material.Neon else STAGE_MATERIALS[stage]
	belt.sparkles[index].Enabled = golden
end

-- Hides the parts from `from` up to the last shown one.
local function hideFrom(belt: Belt, from: number)
	for index = from, belt.shownCount do
		belt.parts[index].Transparency = 1
		belt.sparkles[index].Enabled = false
		belt.partLook[index] = 0
	end
	belt.shownCount = math.min(belt.shownCount, from - 1)
end

--[[
	Makes an empty belt. Its parts live in a folder of their own.
	@param parent where the belt's folder goes
	@param name the folder's name
	@return the belt
]]
function ItemBelt.new(parent: Instance, name: string): Belt
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return {
		folder = folder,
		parts = {},
		sparkles = {},
		partLook = {},
		shownCount = 0,
		positions = {},
		goldenFlags = {},
		sources = {},
		cframes = {},
		moving = {},
		lookSim = nil,
		dropperColors = {},
		dropperAt = {},
		upgraderAt = {},
	}
end

--[[
	Moves the belt's items to where they are at `tick`.
	@param belt the belt
	@param sim the factory to draw; a new sim makes every item take its look again
	@param owned what the factory's owner owns, for finding upgraders
	@param pivot the plot's pivot (the centre of its base's top, facing the middle of the ring)
	@param tick the sim step to draw, with a fraction
	@param every draw only every n-th item (`FactorySim.itemsAt`); 1 draws all
	@return how many items were drawn
]]
function ItemBelt.draw(
	belt: Belt,
	sim: FactorySim.Sim,
	owned: { [string]: boolean },
	pivot: CFrame,
	tick: number,
	every: number
): number
	if sim ~= belt.lookSim then
		relook(belt, sim, owned)
	end
	local positions = belt.positions
	local sources = belt.sources
	local count =
		FactorySim.itemsAt(sim, tick, positions, Config.Factory.maxItemsPerDropper, belt.goldenFlags, sources, every)
	while #belt.parts < count do
		table.insert(belt.parts, newPart(belt))
	end
	local lift = Config.Factory.itemSize * HALF_DIAGONAL
	local spin = math.rad(Config.Art.items.spinPerStud)
	local moving = belt.moving
	local cframes = belt.cframes
	table.clear(moving)
	table.clear(cframes)
	for index = 1, count do
		local distance = positions[index]
		local x, y, z = FactoryLayout.beltPoint(Config.Factory, distance)
		local part = belt.parts[index]
		if part.Transparency ~= 0 then
			part.Transparency = 0
		end
		local source = sources[index]
		setLook(
			belt,
			index,
			belt.goldenFlags[index] == true,
			source,
			passed(belt, belt.dropperAt[source] or 0, distance)
		)
		moving[index] = part
		cframes[index] = pivot * CFrame.new(x, y + lift, z) * CFrame.Angles(0, distance * spin, 0) * TILT
	end
	Workspace:BulkMoveTo(moving, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	hideFrom(belt, count + 1)
	belt.shownCount = count
	return count
end

--[[
	Hides every item on the belt, keeping the parts for later.
	@param belt the belt
]]
function ItemBelt.hide(belt: Belt)
	hideFrom(belt, 1)
end

--[[
	Removes the belt's parts and folder. The belt must not be drawn again.
	@param belt the belt
]]
function ItemBelt.destroy(belt: Belt)
	belt.folder:Destroy()
	table.clear(belt.parts)
	table.clear(belt.sparkles)
	belt.shownCount = 0
end

return ItemBelt
