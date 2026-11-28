--!strict
-- LeaderboardController: draws the board in the middle of the map (ADR 0025) from the rows the server sends. The
-- server ranks; this only shows.
--
-- Streaming-safe: the table is built when the board part streams in and dropped when it leaves.
--
-- State owned: the board's view while it is streamed in.
--
-- Usage, in Main:
--     LeaderboardController.init()
--     LeaderboardController.start()

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local LeaderboardBoard = require(script.Parent.Parent.Views.LeaderboardBoard)
local NumberFormat = require(Shared:WaitForChild("Logic"):WaitForChild("NumberFormat"))
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local WorldKeys = require(Shared:WaitForChild("Util"):WaitForChild("WorldKeys"))

local LeaderboardController = {}

local trove = Trove.new()
local views: { [Instance]: LeaderboardBoard.View } = {}

local function seconds(time: number): string
	return string.format("%.1f", time)
end

local function draw(view: LeaderboardBoard.View)
	local strings = Config.Strings.Leaderboard
	local state: ClientStore.Leaderboard? = ClientStore.get("leaderboard")
	local rows: { { string } } = {}
	if state then
		for _, row in state.rows do
			table.insert(rows, {
				row.name,
				Text.format(strings.rate, { rate = NumberFormat.rate(row.income) }),
				if row.best > 0 then Text.format(strings.time, { time = seconds(row.best) }) else strings.none,
			})
		end
	end
	local footer = if state and state.recordTime > 0
		then Text.format(strings.record, { name = state.recordName, time = seconds(state.recordTime) })
		else strings.noRecord
	view.set(strings.title, { strings.name, strings.income, strings.best }, rows, footer)
end

local function unbind(part: Instance)
	local view = views[part]
	if view then
		view.destroy()
		views[part] = nil
	end
end

local function bind(part: Instance)
	unbind(part)
	if not part:IsA("BasePart") then
		return
	end
	local view = LeaderboardBoard.mount(part, Config.Engagement.leaderboard.rows)
	views[part] = view
	draw(view)
end

--[[
	Nothing to prepare; here so Main treats every controller the same way.
]]
function LeaderboardController.init() end

--[[
	Binds the board when it streams in, and redraws it with every update.
]]
function LeaderboardController.start()
	trove:Connect(CollectionService:GetInstanceAddedSignal(WorldKeys.Tags.Leaderboard), bind)
	trove:Connect(CollectionService:GetInstanceRemovedSignal(WorldKeys.Tags.Leaderboard), unbind)
	for _, part in CollectionService:GetTagged(WorldKeys.Tags.Leaderboard) do
		bind(part)
	end
	trove:Add(ClientStore.changed("leaderboard", function()
		for _, view in views do
			draw(view)
		end
	end))
end

return LeaderboardController
