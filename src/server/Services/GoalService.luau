--!strict
-- GoalService: the goals list (ADR 0025). A few times a second it counts what each player has (machines, levels,
-- income, cash, parkour) with `Logic/Goals`, marks every goal reached as done in their save, pays its reward of some
-- seconds of income, and tells the client, which shows the next goals and their progress.
--
-- State owned: the `goals` section of every save (through DataService.mutate).
--
-- Usage, in Main:
--     GoalService.init()
--     GoalService.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonus = require(ReplicatedStorage.Shared.Logic.Bonus)
local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local FactoryService = require(script.Parent.FactoryService)
local Goals = require(ReplicatedStorage.Shared.Logic.Goals)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)

local TAG = "Goals"

local GoalService = {}

local trove = Trove.new()

local function sendState(player: Player)
	local data = DataService.get(player)
	if data then
		ServerNet.send(player, Remotes.GoalState, { done = data.goals.done })
	end
end

local function check(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	local income = FactoryService.getIncomeRate(player)
	local stats = Goals.stats(
		data.factory.owned,
		data.factory.levels,
		income,
		EconomyService.getCash(player),
		data.bonus.parkourBest
	)
	local reached = Goals.reached(Config.Engagement.goals, data.goals.done, stats)
	if #reached == 0 then
		return
	end
	local saved = DataService.mutate(player, "goals", function(save)
		for _, goal in reached do
			save.goals.done[goal.id] = true
		end
	end)
	if not saved then
		return
	end
	for _, goal in reached do
		local amount = Bonus.worth(income, goal.reward)
		EconomyService.add(player, amount, "goal")
		ServerNet.send(player, Remotes.GoalDone, { id = goal.id, amount = amount })
		Log.info(TAG, "goal done", { userId = player.UserId, goal = goal.id, amount = amount })
	end
	sendState(player)
end

local function checkAll()
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			check(player)
		end
	end
end

--[[
	Nothing to prepare; here so Main treats every service the same way.
]]
function GoalService.init() end

--[[
	Sends each player their done goals once their save loads, and checks goals from then on.
]]
function GoalService.start()
	trove:Add(DataService.profileLoaded:Connect(sendState))
	Scheduler.every("Goals", Config.Engagement.goalChecksPerSecond, checkAll)
	trove:Add(function()
		Scheduler.remove("Goals")
	end)
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			sendState(player)
		end
	end
end

--[[
	Forgets every goal the player has done, for the dev panel's Reset factory.
	@param player the player
	@return true when saved; false when their save is not loaded
]]
function GoalService.reset(player: Player): boolean
	local saved = DataService.mutate(player, "resetGoals", function(save)
		save.goals.done = {}
	end)
	if saved then
		sendState(player)
	end
	return saved
end

return GoalService
