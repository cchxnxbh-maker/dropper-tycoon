--!strict
-- LeaderboardService: the board in the middle of the map (ADR 0025). At init it places a plain board part, tagged
-- `Leaderboard`; every `Engagement.leaderboard.updateSeconds` it ranks the players on the server by income, then by
-- fastest climb (`Logic/Leaderboard`), and sends the rows and the server's record climb to everyone. Each client draws
-- the table on the board.
--
-- State owned: the board part.
--
-- Usage, in Main:
--     LeaderboardService.init()
--     LeaderboardService.start()

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local FactoryService = require(script.Parent.FactoryService)
local Leaderboard = require(ReplicatedStorage.Shared.Logic.Leaderboard)
local ParkourService = require(script.Parent.ParkourService)
local Pieces = require(ReplicatedStorage.Shared.Util.Pieces)
local PropArt = require(ReplicatedStorage.Shared.Logic.PropArt)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)
local WorldKeys = require(ReplicatedStorage.Shared.Util.WorldKeys)

local BOARD_NAME = "Leaderboard"
local STAND_NAME = "LeaderboardStand"
local BOARD_THICKNESS = 1 -- const: the board is a thin slab

local LeaderboardService = {}

local trove = Trove.new()

local function broadcast()
	local entries: { Leaderboard.Entry } = {}
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			table.insert(entries, {
				name = player.DisplayName,
				income = FactoryService.getIncomeRate(player),
				best = ParkourService.getBest(player),
			})
		end
	end
	local rows = Leaderboard.rank(entries, Config.Engagement.leaderboard.rows)
	local name, time = ParkourService.getRecord()
	for _, player in Players:GetPlayers() do
		ServerNet.send(player, Remotes.LeaderboardState, { rows = rows, recordName = name, recordTime = time })
	end
end

--[[
	Places the board.
	@error when `Workspace.Leaderboard` already exists (it is built by code; nothing in the place file may use the name)
]]
function LeaderboardService.init()
	assert(Workspace:FindFirstChild(BOARD_NAME) == nil, "LeaderboardService: Workspace already has a Leaderboard")
	local board = Config.Engagement.leaderboard
	local part = trove:Add(Instance.new("Part"))
	part.Name = BOARD_NAME
	part.Anchored = true
	part.Size = Vector3.new(board.width, board.height, BOARD_THICKNESS)
	part.Position = Vector3.new(board.centre.x, board.lift + board.height / 2, board.centre.z)
	part.Color = Color3.fromHex(Config.Art.board.color)
	part.Material = Enum.Material.SmoothPlastic
	CollectionService:AddTag(part, WorldKeys.Tags.Leaderboard)
	part.Parent = Workspace
	-- Posts, frame, cap and lamps round the board, from the theme (ADR 0034). The board part stays the one the
	-- client draws on, found by its tag.
	local stand = trove:Add(Instance.new("Model"))
	stand.Name = STAND_NAME
	for _, piece in PropArt.boardStand(Config.Art, board, BOARD_THICKNESS) do
		Pieces.make(piece, CFrame.identity, stand)
	end
	stand.Parent = Workspace
end

--[[
	Sends the board to everyone from now on.
]]
function LeaderboardService.start()
	Scheduler.every("Leaderboard", 1 / Config.Engagement.leaderboard.updateSeconds, broadcast)
	trove:Add(function()
		Scheduler.remove("Leaderboard")
	end)
end

return LeaderboardService
