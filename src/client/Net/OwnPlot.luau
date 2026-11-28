--!strict
-- OwnPlot: where the player's own plot stands, worked out from config exactly as the server places it (ADR 0020). Code
-- that draws on the plot (items, effects) turns plot studs into world positions with it.
--
-- State owned: none.
--
-- Usage:
--     local pivot = OwnPlot.pivot()
--     if pivot then part.Position = (pivot * CFrame.new(x, y, z)).Position end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PlotLayout = require(Shared:WaitForChild("Logic"):WaitForChild("PlotLayout"))
local WorldKeys = require(Shared:WaitForChild("Util"):WaitForChild("WorldKeys"))

local OwnPlot = {}

--[[
	The pivot of the player's plot: the centre of its base's top, facing the middle of the ring.
	@return the pivot; nil while the player has no plot or the plots have not streamed in
]]
function OwnPlot.pivot(): CFrame?
	local plots = Workspace:FindFirstChild("Plots")
	if plots == nil then
		return nil
	end
	for _, model in plots:GetChildren() do
		local index = model:GetAttribute(WorldKeys.Attributes.PlotIndex)
		if
			model:GetAttribute(WorldKeys.Attributes.OwnerUserId) == Players.LocalPlayer.UserId
			and type(index) == "number"
		then
			local slot = PlotLayout.ring(Config.Plots.count, Config.Plots.ringRadius)[index]
			if slot then
				return CFrame.new(slot.x, Config.Plots.baseThickness, slot.z) * CFrame.Angles(0, slot.yaw, 0)
			end
		end
	end
	return nil
end

return OwnPlot
