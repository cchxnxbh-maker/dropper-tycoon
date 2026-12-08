--!strict
-- FactoryViewController: draws the ore items riding the player's conveyor, and the conveyors of plots they visit
-- (plan sections 4.4 and 4.12, ADR 0021, ADR 0027, ADR 0035).
--
-- Items are never sent by the server. `Net/FactoryMirror` and `Net/PlotMirrors` build the same `FactorySim` as the
-- server from the factory states it sent, work out the current step from the shared server clock, and the sim says
-- where every item is. So items reach the collector on the very step the server pays for them. Each plot's items are
-- one `Views/ItemBelt`.
--
-- The player's own plot is always drawn in full. Another plot is drawn while the camera is within
-- `Config.Factory.visit.range` studs of its base (`Logic/Visiting`); past `visit.itemCap` items across those plots,
-- only every second or third item is drawn. A plot whose owner leaves loses its belt.
--
-- State owned: the item belts, in `Workspace.Items`.
--
-- Usage, in Main:
--     FactoryViewController.init()
--     FactoryViewController.start()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local FactoryMirror = require(script.Parent.Parent.Net.FactoryMirror)
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))
local ItemBelt = require(script.Parent.Parent.Views.ItemBelt)
local OwnPlot = require(script.Parent.Parent.Net.OwnPlot)
local PlotMirrors = require(script.Parent.Parent.Net.PlotMirrors)
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Visiting = require(Shared:WaitForChild("Logic"):WaitForChild("Visiting"))

local FactoryViewController = {}

local trove = Trove.new()
local folder: Folder
local ownBelt: ItemBelt.Belt
local ownPivot: CFrame? = nil
local ownIndex: number? = nil

-- Every plot's pivot, from config, worked out once.
local pivots: { [number]: CFrame } = {}
-- A belt for each other plot drawn at least once, by plot index.
local belts: { [number]: ItemBelt.Belt } = {}
-- The plots near enough to draw this frame, with the step each is at. Reused every frame.
local nearTicks: { [number]: number } = {}

local function findOwnPlot()
	ownIndex = OwnPlot.index()
	ownPivot = OwnPlot.pivot()
end

local function drawOwn(now: number)
	local sim = FactoryMirror.sim()
	local state: ClientStore.Factory? = ClientStore.get("factory")
	if sim == nil or state == nil then
		return
	end
	if ownPivot == nil then
		findOwnPlot()
		if ownPivot == nil then
			return
		end
	end
	ItemBelt.draw(ownBelt, sim, state.owned, ownPivot :: CFrame, FactoryMirror.tickAt(now), 1)
end

local function drawVisited(now: number)
	local camera = Workspace.CurrentCamera
	local mirrors = PlotMirrors.all()
	local visit = Config.Factory.visit
	local half = Config.Plots.baseSize / 2
	table.clear(nearTicks)
	local total = 0
	if camera then
		local eye = camera.CFrame.Position
		for index, mirror in mirrors do
			local pivot = pivots[index]
			if index ~= ownIndex and pivot then
				local here = pivot:PointToObjectSpace(eye)
				if Visiting.distance(here.X, here.Y, here.Z, half) <= visit.range then
					local tick = PlotMirrors.tickAt(mirror, now)
					nearTicks[index] = tick
					total += FactorySim.countAt(mirror.sim, tick, Config.Factory.maxItemsPerDropper)
				end
			end
		end
	end
	local every = Visiting.stride(total, visit.itemCap, visit.maxStride)
	for index, tick in nearTicks do
		local mirror = mirrors[index]
		local belt = belts[index]
		if belt == nil then
			belt = ItemBelt.new(folder, "Plot" .. index)
			belts[index] = belt
		end
		ItemBelt.draw(belt, mirror.sim, mirror.owned, pivots[index], tick, every)
	end
	for index, belt in belts do
		if mirrors[index] == nil or index == ownIndex then
			ItemBelt.destroy(belt)
			belts[index] = nil
		elseif nearTicks[index] == nil then
			ItemBelt.hide(belt)
		end
	end
end

local function render()
	local now = Workspace:GetServerTimeNow()
	drawOwn(now)
	drawVisited(now)
end

--[[
	Makes the folder the item belts live in and works out where every plot stands.
]]
function FactoryViewController.init()
	folder = trove:Add(Instance.new("Folder"))
	folder.Name = "Items"
	folder.Parent = Workspace
	ownBelt = ItemBelt.new(folder, "Own")
	for index = 1, Config.Plots.count do
		local pivot = OwnPlot.pivotOf(index)
		if pivot then
			pivots[index] = pivot
		end
	end
end

--[[
	Follows the factory states and draws the items every frame.
]]
function FactoryViewController.start()
	trove:Add(ClientStore.changed("factory", function()
		-- A rebirth or a rejoin may have moved the player to another plot; find it again.
		findOwnPlot()
	end))
	Scheduler.onRender("ItemVisuals", render)
end

return FactoryViewController
