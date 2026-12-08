--!strict
-- Pieces: turns the plain boxes that the art modules return (`Logic/MachineArt`, `Logic/PlotArt`, `Logic/Scenery`,
-- `Logic/PropArt`, `Logic/TowerArt`) into anchored Roblox parts (ADR 0027, ADR 0034). It is the one place a piece's
-- shape, material, turn, light and solidity become instance properties, so every service that draws something uses
-- the same rules. Moved here from `PlotService/Builder` in art pass 2, when the parkour tower, the leaderboard and the
-- cash drops started drawing from pieces too.
--
-- State owned: none. It makes instances and hands them back.
--
-- Usage:
--     for _, piece in TowerArt.pieces(Config.Bonus.parkour, Config.Art) do
--         Pieces.make(piece, CFrame.identity, model)
--     end

local Shared = script.Parent.Parent
local FactoryLayout = require(Shared.Logic.FactoryLayout)
local WorldKeys = require(script.Parent.WorldKeys)

local Pieces = {}

local ELLIPSOID = "Ellipsoid"
local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
	Ball = Enum.PartType.Ball,
	Wedge = Enum.PartType.Wedge,
}

--[[
	Makes one anchored part from a piece, with its shape, material, turn, light and solidity when it has them.
	@param box the piece, in studs from `pivot`
	@param pivot the frame the piece is placed in: a plot's pivot, a pad, or `CFrame.identity` for world studs
	@param parent where the part goes; nil leaves it unparented, for a caller that tags it first
	@return the part
	@error when the piece names a shape or material Roblox does not have
]]
function Pieces.make(box: FactoryLayout.Box, pivot: CFrame, parent: Instance?): Part
	local made = Instance.new("Part")
	made.Name = box.name
	made.Anchored = true
	made.Size = Vector3.new(box.sx, box.sy, box.sz)
	made.CFrame = pivot
		* CFrame.new(box.x, box.y, box.z)
		* CFrame.Angles(math.rad(box.rx or 0), math.rad(box.ry or 0), math.rad(box.rz or 0))
	made.Color = Color3.fromHex(box.color)
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	if box.shape == ELLIPSOID then
		-- Roblox balls are always round; a sphere mesh stretches to the part's size, so it can be squashed.
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = made
	elseif box.shape then
		made.Shape = assert(SHAPES[box.shape], `Pieces: unknown shape {box.shape}`)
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
	made:SetAttribute(WorldKeys.Attributes.ShownTransparency, made.Transparency)
	made:SetAttribute(WorldKeys.Attributes.ShownSolid, made.CanCollide)
	made.Parent = parent
	return made
end

return Pieces
