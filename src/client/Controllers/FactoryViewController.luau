--!strict
-- FactoryViewController: draws the ore items riding the player's conveyor (plan section 4.4, ADR 0021, ADR 0027).
--
-- Items are never sent by the server. `Net/FactoryMirror` builds the same `FactorySim` from the `FactoryState` the
-- server sent (what is owned, each dropper's start step, and the step at a moment of server time), works out the
-- current step from the shared server clock, and asks the sim where every item is. So the items reach the collector on
-- the very step the server pays for them. The parts are anchored and never collide, touch or block anything; they are
-- only a picture (ADR 0002). Only the player's own plot is drawn for now; other plots join with the level of detail
-- rules (plan section 4.12).
--
-- Each item is a tilted chunk in its dropper's colour that turns as it rides. It starts as raw ore, turns to shiny
-- metal after `Art.items.refinedAfter` upgraders and is polished after `polishedAfter`, so the line shows its work
-- (ADR 0027). A golden item (ADR 0025) is drawn gold, glowing and sparkling.
--
-- State owned: a pool of item parts in `Workspace.Items`.
--
-- Usage, in Main:
--     FactoryViewController.init()
--     FactoryViewController.start()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local FactoryLayout = require(Shared:WaitForChild("Logic"):WaitForChild("FactoryLayout"))
local FactoryMirror = require(script.Parent.Parent.Net.FactoryMirror)
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))
local OwnPlot = require(script.Parent.Parent.Net.OwnPlot)
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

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

local FactoryViewController = {}

local trove = Trove.new()
local folder: Folder
local plotPivot: CFrame? = nil

-- Reused every frame, so drawing allocates nothing.
local positions: { number } = {}
local goldenFlags: { boolean } = {}
local sources: { number } = {}
local parts: { BasePart } = {}
-- The look each pooled part has now, as a key: which dropper and stage, or golden; 0 for none yet.
local partLook: { number } = {}
local sparkles: { Sparkles } = {}
local goldenColor = Color3.fromHex(Config.Factory.colors.golden)
local plainColor = Color3.fromHex(Config.Factory.colors.item)
local cframes: { CFrame } = {}
local moving: { BasePart } = {}
local shownCount = 0

-- The sim the dropper looks below were worked out for, and each of its droppers' colour and place on the belt.
local lookSim: FactorySim.Sim? = nil
local dropperColors: { Color3 } = {}
local dropperAt: { number } = {}
-- Where the player's upgraders stand on the belt, sorted.
local upgraderAt: { number } = {}

local function relook(sim: FactorySim.Sim)
	lookSim = sim
	table.clear(dropperColors)
	table.clear(dropperAt)
	for index, dropper in sim.droppers do
		local accent = Config.Art.accents[dropper.id]
		dropperColors[index] = if accent then Color3.fromHex(accent) else plainColor
		dropperAt[index] = dropper.at
	end
	table.clear(upgraderAt)
	local state: ClientStore.Factory? = ClientStore.get("factory")
	if state then
		for id in state.owned do
			local def = Config.Buildables[id]
			if def and def.kind == "Upgrader" and def.params.at then
				table.insert(upgraderAt, def.params.at)
			end
		end
	end
	table.sort(upgraderAt)
	-- Every part takes its look again on the next frame.
	table.clear(partLook)
end

-- How many upgraders an item has passed between its dropper and where it is now.
local function passed(from: number, now: number): number
	local count = 0
	for _, at in upgraderAt do
		if at > now then
			break
		end
		if at > from then
			count += 1
		end
	end
	return count
end

local function newPart(): BasePart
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
	table.insert(sparkles, sparkle)
	part.Parent = folder
	return part
end

-- Gives a pooled part the look of an item from dropper `source` that has passed `upgrades` upgraders.
local function setLook(index: number, golden: boolean, source: number, upgrades: number)
	local items = Config.Art.items
	local stage = if upgrades >= items.polishedAfter
		then #STAGE_MATERIALS
		elseif upgrades >= items.refinedAfter then math.min(2, #STAGE_MATERIALS)
		else 1
	local key = if golden then GOLDEN_KEY else source * #STAGE_MATERIALS + stage
	if partLook[index] == key then
		return
	end
	partLook[index] = key
	local part = parts[index]
	part.Color = if golden then goldenColor else dropperColors[source] or plainColor
	part.Material = if golden then Enum.Material.Neon else STAGE_MATERIALS[stage]
	sparkles[index].Enabled = golden
end

-- Enough parts for every dropper's fullest belt.
local function grow(sim: FactorySim.Sim)
	local needed = #sim.droppers * Config.Factory.maxItemsPerDropper
	while #parts < needed do
		table.insert(parts, newPart())
	end
end

local function render()
	local current = FactoryMirror.sim()
	if current == nil then
		return
	end
	if current ~= lookSim then
		relook(current)
	end
	grow(current)
	if plotPivot == nil then
		plotPivot = OwnPlot.pivot()
		if plotPivot == nil then
			return
		end
	end
	local pivot = plotPivot :: CFrame
	local tick = FactoryMirror.tickAt(Workspace:GetServerTimeNow())
	local count = math.min(
		#parts,
		FactorySim.itemsAt(current, tick, positions, Config.Factory.maxItemsPerDropper, goldenFlags, sources)
	)
	local lift = Config.Factory.itemSize * HALF_DIAGONAL
	local spin = math.rad(Config.Art.items.spinPerStud)
	table.clear(moving)
	table.clear(cframes)
	for index = 1, count do
		local distance = positions[index]
		local x, y, z = FactoryLayout.beltPoint(Config.Factory, distance)
		local part = parts[index]
		if part.Transparency ~= 0 then
			part.Transparency = 0
		end
		local source = sources[index]
		setLook(index, goldenFlags[index] == true, source, passed(dropperAt[source] or 0, distance))
		moving[index] = part
		cframes[index] = pivot * CFrame.new(x, y + lift, z) * CFrame.Angles(0, distance * spin, 0) * TILT
	end
	Workspace:BulkMoveTo(moving, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	for index = count + 1, shownCount do
		parts[index].Transparency = 1
		sparkles[index].Enabled = false
		partLook[index] = 0
	end
	shownCount = count
end

--[[
	Makes the folder the item parts live in.
]]
function FactoryViewController.init()
	folder = trove:Add(Instance.new("Folder"))
	folder.Name = "Items"
	folder.Parent = Workspace
end

--[[
	Follows the player's factory state and draws the items every frame.
]]
function FactoryViewController.start()
	trove:Add(ClientStore.changed("factory", function()
		-- A purchase may have moved the plot's machines; find the plot again in case it changed.
		plotPivot = OwnPlot.pivot()
	end))
	Scheduler.onRender("ItemVisuals", render)
end

return FactoryViewController
