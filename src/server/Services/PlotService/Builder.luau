--!strict
-- PlotService/Builder: makes the parts of a plot (task 10), of the factory on it (task 12) and of the valley round the
-- plots (ADR 0027). Split from PlotService
-- so that file keeps to who holds which plot. Parts are a display of what the services hold, never the truth.
--
-- State owned: none. It makes instances and hands them back.
--
-- Usage:
--     local plot = Builder.plot(slot, folder)
--     Builder.box(FactoryLayout.pad(def, Config.Factory), plot.pivot, plot.pads)
--     Builder.scenery(sceneryFolder)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local FactoryLayout = require(ReplicatedStorage.Shared.Logic.FactoryLayout)
local PlotArt = require(ReplicatedStorage.Shared.Logic.PlotArt)
local PlotLayout = require(ReplicatedStorage.Shared.Logic.PlotLayout)
local Scenery = require(ReplicatedStorage.Shared.Logic.Scenery)
local WorldKeys = require(ReplicatedStorage.Shared.Util.WorldKeys)

export type Plot = { index: number, model: Model, spawn: CFrame, pivot: CFrame, machines: Folder, pads: Folder }

-- How far above the spawn pad a character is placed, so its feet clear the pad. A fact of the default character size.
local SPAWN_CLEARANCE = 4 -- const: a standard character's hip height plus a margin, not a tuning value

local Attributes = WorldKeys.Attributes
local Parts = WorldKeys.PlotParts

local Builder = {}

local function part(name: string, size: Vector3, cframe: CFrame, color: string, parent: Instance): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Anchored = true
	made.Size = size
	made.CFrame = cframe
	made.Color = Color3.fromHex(color)
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = parent
	return made
end

--[[
	Builds one empty plot in `folder`. Its pivot is the centre of the base's top face, turned to face the middle of the ring.
	@param slot where the plot sits in the ring
	@param folder where the model goes
	@return the plot's parts and places
]]
function Builder.plot(slot: PlotLayout.Slot, folder: Folder): Plot
	local shape = Config.Plots
	local colors = shape.colors
	local top = shape.baseThickness
	local pivot = CFrame.new(slot.x, top, slot.z) * CFrame.Angles(0, slot.yaw, 0)
	-- The front edge faces the middle, which is the pivot's look direction: negative Z in its own space.
	local front = -shape.baseSize / 2

	local model = Instance.new("Model")
	model.Name = `Plot{slot.index}`

	local base = part(
		Parts.Base,
		Vector3.new(shape.baseSize, shape.baseThickness, shape.baseSize),
		pivot * CFrame.new(0, -shape.baseThickness / 2, 0),
		colors.base,
		model
	)
	base.Material = Enum.Material.Concrete
	model.PrimaryPart = base
	-- The factory floor on the slab (ADR 0027): steel plates inside a hazard-striped band.
	for _, piece in PlotArt.pieces(Config.Art, shape) do
		Builder.box(piece, pivot, model)
	end

	local spawnCFrame = pivot * CFrame.new(0, 0, front + shape.spawnInset)
	local pad = part(
		Parts.Spawn,
		Vector3.new(shape.spawnSize, shape.padThickness, shape.spawnSize),
		spawnCFrame * CFrame.new(0, shape.padThickness / 2, 0),
		colors.spawn,
		model
	)
	pad.Material = Enum.Material.Neon

	local sign = part(
		Parts.Sign,
		Vector3.new(shape.signWidth, shape.signHeight, shape.signThickness),
		pivot * CFrame.new(0, shape.signLift + shape.signHeight / 2, front + shape.signThickness / 2),
		colors.sign,
		model
	)
	sign.CanCollide = false

	local machines = Instance.new("Folder")
	machines.Name = Parts.Machines
	machines.Parent = model
	local pads = Instance.new("Folder")
	pads.Name = Parts.Pads
	pads.Parent = model

	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model.WorldPivot = pivot
	model:SetAttribute(Attributes.PlotIndex, slot.index)
	model:SetAttribute(Attributes.OwnerUserId, 0)
	model:SetAttribute(Attributes.OwnerName, "")
	CollectionService:AddTag(model, WorldKeys.Tags.Plot)
	model.Parent = folder

	-- Characters arrive facing into the plot, away from the middle.
	local arrival = spawnCFrame * CFrame.new(0, SPAWN_CLEARANCE, 0) * CFrame.Angles(0, math.pi, 0)
	return { index = slot.index, model = model, spawn = arrival, pivot = pivot, machines = machines, pads = pads }
end

--[[
	Builds the valley round the plots (ADR 0027): ground, plaza, paths, lamps, trees, rocks, and the hills and mountains
	beyond, all from `Logic/Scenery`, and sets the sky's clouds. None of it is gameplay.
	@param folder where the parts go
]]
function Builder.scenery(folder: Instance)
	for _, piece in Scenery.pieces(Config.Art, Config.Plots) do
		Builder.box(piece, CFrame.identity, folder)
	end
	-- The grass is terrain, whose swaying blades look like grass close up and never tile into a checker from afar.
	local terrain = Workspace.Terrain
	local plan = Scenery.terrain(Config.Art, Config.Plots)
	local grass = plan.grass
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromHex(grass.color))
	terrain:FillBlock(
		CFrame.new(grass.x, grass.y, grass.z),
		Vector3.new(grass.sx, grass.sy, grass.sz),
		Enum.Material.Grass
	)
	for _, clearing in plan.clearings do
		if clearing.shape == "Cylinder" then
			terrain:FillCylinder(
				CFrame.new(clearing.x, clearing.y, clearing.z),
				clearing.sx,
				clearing.sy / 2,
				Enum.Material.Air
			)
		else
			terrain:FillBlock(
				CFrame.new(clearing.x, clearing.y, clearing.z) * CFrame.Angles(0, math.rad(clearing.ry or 0), 0),
				Vector3.new(clearing.sx, clearing.sy, clearing.sz),
				Enum.Material.Air
			)
		end
	end
	-- Roblox's own clouds need no images. They belong to Terrain, so one set serves the whole sky.
	local sky = Config.Art.sky
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = sky.cloudCover
	clouds.Density = sky.cloudDensity
	clouds.Color = Color3.fromHex(sky.cloudColor)
	clouds.Parent = Workspace.Terrain
end

--[[
	Removes every machine and pad from a plot.
	@param plot the plot
]]
function Builder.clearFactory(plot: Plot)
	plot.machines:ClearAllChildren()
	plot.pads:ClearAllChildren()
end

local ELLIPSOID = "Ellipsoid"
local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
	Ball = Enum.PartType.Ball,
	Wedge = Enum.PartType.Wedge,
}

--[[
	Makes one anchored part from a layout box, with its shape, material, turn, light and solidity when it has them
	(ADR 0027).
	@param box the box, in studs from `pivot`
	@param pivot the plot's pivot, or any frame the box is placed in
	@param parent where the part goes
	@return the part
	@error when the box names a shape or material Roblox does not have
]]
function Builder.box(box: FactoryLayout.Box, pivot: CFrame, parent: Instance): Part
	local cframe = pivot
		* CFrame.new(box.x, box.y, box.z)
		* CFrame.Angles(math.rad(box.rx or 0), math.rad(box.ry or 0), math.rad(box.rz or 0))
	local made = part(box.name, Vector3.new(box.sx, box.sy, box.sz), cframe, box.color, parent)
	if box.shape == ELLIPSOID then
		-- Roblox balls are always round; a sphere mesh stretches to the part's size, so it can be squashed.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = made
	elseif box.shape then
		made.Shape = assert(SHAPES[box.shape], `Builder: unknown shape {box.shape}`)
	end
	if box.material then
		made.Material = (Enum.Material :: any)[box.material]
	end
	if box.transparency then
		made.Transparency = box.transparency
	end
	if box.solid == false then
		made.CanCollide = false
		made.CanQuery = false
	end
	if box.lightRange then
		local light = Instance.new("PointLight")
		light.Color = made.Color
		light.Range = box.lightRange
		light.Brightness = box.lightBrightness or 1
		light.Shadows = false
		light.Parent = made
	end
	made:SetAttribute(Attributes.ShownTransparency, made.Transparency)
	made:SetAttribute(Attributes.ShownSolid, made.CanCollide)
	return made
end

--[[
	Of the machines of one kind on a plot that share a place on the line (conveyors, collectors), shows only the best
	(`FactoryLayout.rank`), so two belts or two bins never draw over each other. Other kinds are left alone.
	@param plot the plot
	@param kind the kind just placed
]]
function Builder.showBestOfKind(plot: Plot, kind: string)
	local best: Instance? = nil
	local bestRank = -math.huge
	local same: { Instance } = {}
	for _, model in plot.machines:GetChildren() do
		local def = Config.Buildables[model.Name]
		local rank = if def and def.kind == kind then FactoryLayout.rank(def) else nil
		if rank then
			table.insert(same, model)
			-- Ties go to the lower ID, so the choice never depends on the order children are listed in.
			if rank > bestRank or (rank == bestRank and best ~= nil and model.Name < best.Name) then
				best = model
				bestRank = rank
			end
		end
	end
	for _, model in same do
		local shown = model == best
		for _, child in model:GetDescendants() do
			if child:IsA("BasePart") then
				local transparency = child:GetAttribute(Attributes.ShownTransparency)
				child.Transparency = if not shown then 1 elseif type(transparency) == "number" then transparency else 0
				child.CanCollide = shown and child:GetAttribute(Attributes.ShownSolid) ~= false
			elseif child:IsA("Light") then
				child.Enabled = shown
			end
		end
	end
end

return Builder
