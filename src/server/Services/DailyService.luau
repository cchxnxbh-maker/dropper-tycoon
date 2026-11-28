--!strict
-- DailyService: the daily login streak (ADR 0025). A few seconds after a player's save loads, and again whenever a new
-- UTC day starts while they play, it asks `Logic/Daily` whether today's reward is due; if so it saves the day and the
-- streak, pays the day's reward of some seconds of income, and tells the client. The same reward for everyone: never
-- random, never paid for.
--
-- State owned: the `daily` section of every save (through DataService.mutate), and when each player's save loaded.
--
-- Usage, in Main:
--     DailyService.init()
--     DailyService.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Daily = require(ReplicatedStorage.Shared.Logic.Daily)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FactoryService = require(script.Parent.FactoryService)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)

local TAG = "Daily"
local CHECKS_PER_SECOND = 0.5 -- const: how often the day is looked at, not a tuning value

local DailyService = {}

local trove = Trove.new()
local loadedAt: { [Player]: number } = {}

local function pay(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local today = Daily.dayOf(os.time())
	local due, streak = Daily.next(data.daily.lastDay, data.daily.streak, today)
	if not due then
		return
	end
	local saved = DataService.mutate(player, "daily", function(save)
		save.daily.lastDay = today
		save.daily.streak = streak
	end)
	if not saved then
		return
	end
	local amount = Daily.reward(streak, Config.Engagement.daily.rewards, FactoryService.getIncomeRate(player))
	EconomyService.add(player, amount, "daily")
	ServerNet.send(player, Remotes.DailyPaid, { day = streak, amount = amount })
	Log.info(TAG, "daily reward paid", { userId = player.UserId, day = streak, amount = amount })
end

local function checkAll()
	local now = Workspace:GetServerTimeNow()
	for player, at in loadedAt do
		if now - at >= Config.Engagement.daily.delaySeconds and DataService.isPlaying(player) then
			pay(player)
		end
	end
end

--[[
	Nothing to prepare; here so Main treats every service the same way.
]]
function DailyService.init() end

--[[
	Notes when each save loads and pays the day's reward once the delay has passed.
]]
function DailyService.start()
	trove:Add(DataService.profileLoaded:Connect(function(player: Player)
		loadedAt[player] = Workspace:GetServerTimeNow()
	end))
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		loadedAt[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			loadedAt[player] = Workspace:GetServerTimeNow()
		end
	end
	Scheduler.every("Daily", CHECKS_PER_SECOND, checkAll)
	trove:Add(function()
		Scheduler.remove("Daily")
	end)
end

--[[
	Forgets the player's streak and pays day 1 again after the usual delay, for the dev panel's Reset factory.
	@param player the player
	@return true when saved; false when their save is not loaded
]]
function DailyService.reset(player: Player): boolean
	local saved = DataService.mutate(player, "resetDaily", function(save)
		save.daily.lastDay = 0
		save.daily.streak = 0
	end)
	if saved then
		loadedAt[player] = Workspace:GetServerTimeNow()
	end
	return saved
end

return DailyService
