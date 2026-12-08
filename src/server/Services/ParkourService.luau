--!strict
-- ParkourService: the parkour course in the middle of the map and its reward (ADR 0024).
--
-- At init it builds the course from `Config.Bonus.parkour` (places from `Logic/ParkourLayout`, looks from
-- `Logic/TowerArt`) in `Workspace.Parkour`: platforms spiralling round a brick chimney up to a finish platform. A player whose character reaches the finish
-- asks for the reward; the server checks the character stands at the finish and the wait since their last claim is
-- over, then pays `Logic/Bonus.worth` of their factory's income and saves the claim time, so rejoining does not skip
-- the wait. Everyone on the server is told who finished.
--
-- Climb timer (ADR 0025): ten times a second the server looks where each character is (`ParkourLayout.where`).
-- Standing on the first platform holds the timer at zero; leaving it starts the timer, and dropping to the ground
-- stops it. Reaching the finish stops it and counts the time, reward or not: a new personal best is saved, and the
-- server's fastest climb since it started is announced to everyone. A climb faster than `minSeconds` is not believed.
--
-- State owned: the course model, the `bonus` section of every save (through DataService.mutate), each player's climb
-- timer, and the server's record climb.
--
-- Usage, in Main:
--     ParkourService.init()
--     ParkourService.start()
-- From the handler:
--     ParkourService.claim(player)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Bonus = require(ReplicatedStorage.Shared.Logic.Bonus)
local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FactoryService = require(script.Parent.FactoryService)
local Leaderboard = require(ReplicatedStorage.Shared.Logic.Leaderboard)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local ParkourLayout = require(ReplicatedStorage.Shared.Logic.ParkourLayout)
local Pieces = require(ReplicatedStorage.Shared.Util.Pieces)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local TowerArt = require(ReplicatedStorage.Shared.Logic.TowerArt)
local Trove = require(ReplicatedStorage.Packages.Trove)
local WorldKeys = require(ReplicatedStorage.Shared.Util.WorldKeys)

local TAG = "Parkour"
local MODEL_NAME = "Parkour"
-- The finish platform's name, as `ParkourLayout.platforms` gives it.
local FINISH_NAME = "Finish"
local TRACKS_PER_SECOND = 10 -- const: how often characters are found on the course, not a tuning value
local TIME_STEP = 0.1 -- const: climb times are kept to a tenth of a second

type Timer = { startedAt: number, onStart: boolean }

local ParkourService = {}

local trove = Trove.new()
local timers: { [Player]: Timer } = {}
local recordName = ""
local recordTime = 0

-- Server time at which the player may claim again; 0 when they may now.
local function readyAt(player: Player): number
	local data = DataService.get(player)
	if data == nil then
		return 0
	end
	local unix = Bonus.parkourReadyAt(data.bonus.parkourClaimedAt, Config.Bonus.parkour.cooldownSeconds)
	local wait = unix - os.time()
	return if wait > 0 then Workspace:GetServerTimeNow() + wait else 0
end

local function sendState(player: Player)
	local data = DataService.get(player)
	local best = if data then data.bonus.parkourBest else 0
	ServerNet.send(player, Remotes.ParkourState, { readyAt = readyAt(player), best = best })
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function setTimer(player: Player, timer: Timer, startedAt: number)
	timer.startedAt = startedAt
	ServerNet.send(player, Remotes.ParkourTimer, { startedAt = startedAt })
end

-- Starts, holds or stops each player's climb timer from where their character is.
local function track()
	local now = Workspace:GetServerTimeNow()
	local parkour = Config.Bonus.parkour
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root == nil or not DataService.isPlaying(player) then
			continue
		end
		local timer = timers[player]
		if timer == nil then
			timer = { startedAt = 0, onStart = false }
			timers[player] = timer
		end
		local position = root.Position
		local where = ParkourLayout.where(parkour, position.X, position.Y, position.Z)
		if where == "start" then
			timer.onStart = true
			timer.startedAt = now
		elseif timer.onStart then
			timer.onStart = false
			setTimer(player, timer, timer.startedAt)
		elseif timer.startedAt > 0 and (where == "ground" or now - timer.startedAt > parkour.timerMaxSeconds) then
			setTimer(player, timer, 0)
		end
	end
end

-- Counts a finished climb: the player's best, and the server's record.
local function finishClimb(player: Player)
	local timer = timers[player]
	if timer == nil or timer.startedAt <= 0 or timer.onStart then
		return
	end
	local time = math.round((Workspace:GetServerTimeNow() - timer.startedAt) / TIME_STEP) * TIME_STEP
	setTimer(player, timer, 0)
	if time < Config.Bonus.parkour.minSeconds then
		Log.warn(TAG, "parkour climb too fast to believe", { userId = player.UserId, seconds = time })
		return
	end
	local data = DataService.get(player)
	local best = data ~= nil and Leaderboard.isBetter(time, data.bonus.parkourBest)
	if best then
		DataService.mutate(player, "parkourBest", function(save)
			save.bonus.parkourBest = time
		end)
	end
	ServerNet.send(player, Remotes.ParkourClimbed, { time = time, best = best })
	local record = Leaderboard.isBetter(time, recordTime)
	if record then
		recordName = player.DisplayName
		recordTime = time
	end
	for _, other in Players:GetPlayers() do
		if other ~= player or record then
			ServerNet.send(other, Remotes.ParkourFinished, { name = player.DisplayName, time = time, record = record })
		end
	end
	sendState(player)
end

--[[
	Builds the course in `Workspace.Parkour`. Call once, before `start`.
	@error when `Workspace.Parkour` already exists (it is built by code; nothing in the place file may use the name)
]]
function ParkourService.init()
	assert(Workspace:FindFirstChild(MODEL_NAME) == nil, "ParkourService: Workspace already has a Parkour model")
	local model = trove:Add(Instance.new("Model"))
	model.Name = MODEL_NAME
	-- The platforms, the chimney they spiral round and its dressing, all from the theme (ADR 0034).
	for _, piece in TowerArt.pieces(Config.Bonus.parkour, Config.Art) do
		local part = Pieces.make(piece, CFrame.identity, nil)
		if piece.name == FINISH_NAME then
			CollectionService:AddTag(part, WorldKeys.Tags.ParkourFinish)
		end
		part.Parent = model
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = Workspace
end

--[[
	Tells each player when their reward is ready, once their save has loaded.
]]
function ParkourService.start()
	trove:Add(DataService.profileLoaded:Connect(sendState))
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		timers[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			sendState(player)
		end
	end
	Scheduler.every("ParkourTimer", TRACKS_PER_SECOND, track)
	trove:Add(function()
		Scheduler.remove("ParkourTimer")
	end)
end

--[[
	The player's fastest climb.
	@param player the player
	@return seconds; 0 when they never finished, or their save is not loaded
]]
function ParkourService.getBest(player: Player): number
	local data = DataService.get(player)
	return if data then data.bonus.parkourBest else 0
end

--[[
	The fastest climb on this server since it started.
	@return the climber's display name and the time in seconds; "" and 0 when nobody has finished
]]
function ParkourService.getRecord(): (string, number)
	return recordName, recordTime
end

--[[
	The player reached the finish: counts their climb time, and pays the reward if their wait is over.
	@param player who asked
	@return the amount paid; nil when they were not at the finish, the wait is not over, or the save could not take
	the claim
]]
function ParkourService.claim(player: Player): number?
	local data = DataService.get(player)
	local root = rootOf(player)
	if data == nil or root == nil then
		return nil
	end
	local parkour = Config.Bonus.parkour
	local x, y, z = ParkourLayout.finish(parkour)
	local distance = (root.Position - Vector3.new(x, y, z)).Magnitude
	if distance > parkour.reach + parkour.finishSize / 2 then
		-- An honest touch is always close; far means the client asked for something it did not do.
		Log.warn(TAG, "parkour reward asked from away from the finish", {
			userId = player.UserId,
			distance = math.round(distance),
		})
		return nil
	end
	finishClimb(player)
	if readyAt(player) > 0 then
		return nil
	end
	local claimedAt = os.time()
	local saved = DataService.mutate(player, "parkour", function(save)
		save.bonus.parkourClaimedAt = claimedAt
	end)
	if not saved then
		return nil
	end
	local amount = Bonus.worth(FactoryService.getIncomeRate(player), parkour)
	EconomyService.add(player, amount, "parkour")
	ServerNet.send(player, Remotes.BonusPaid, { kind = "parkour", amount = amount })
	sendState(player)
	Log.info(TAG, "parkour reward paid", { userId = player.UserId, amount = amount })
	return amount
end

return ParkourService
