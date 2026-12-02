--!strict
-- TutorialService: the new-player tutorial (ADR 0030). A few times a second it works out which step each player is on
-- from the machines they own (`Logic/Tutorial`) and tells their client when the step changes; the client points at the
-- step's pad and shows its line. When every step is finished, or the player presses Skip, the save's `tutorial.done`
-- is set and the client is told the tutorial is over. The tutorial pays nothing and changes nothing else, so a player
-- who never sees it loses nothing.
--
-- Steps are finished by purchases PurchaseService already checks and saves, so this service only reads the save.
--
-- State owned: the `tutorial` section of every save (through DataService.mutate), and the last step sent to each
-- player.
--
-- Usage, in Main:
--     TutorialService.init()
--     TutorialService.start()
-- From the RequestSkipTutorial handler:
--     TutorialService.skip(player)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Tutorial = require(ReplicatedStorage.Shared.Logic.Tutorial)

local TAG = "Tutorial"
local STEP_NAME = "Tutorial"

local TutorialService = {}

local trove = Trove.new()
-- The step last sent to each player, so the client hears only of changes. 0 means nothing sent yet.
local sent: { [Player]: number } = {}

local function send(player: Player, step: number, done: boolean)
	sent[player] = if done then 0 else step
	ServerNet.send(player, Remotes.TutorialState, { step = step, done = done })
end

-- Sets `done`, logs how it ended and tells the client.
local function finish(player: Player, how: string): boolean
	local saved = DataService.mutate(player, "tutorial", function(save)
		save.tutorial.done = true
	end)
	if saved then
		Log.info(TAG, "tutorial over", { userId = player.UserId, how = how })
		send(player, #Config.Engagement.tutorial.steps, true)
	end
	return saved
end

local function check(player: Player)
	local data = DataService.get(player)
	if data == nil or data.tutorial.done then
		return
	end
	local steps = Config.Engagement.tutorial.steps
	local step = Tutorial.current(steps, data.factory.owned, data.factory.levels)
	if step > #steps then
		finish(player, "finished")
	elseif sent[player] ~= step then
		send(player, step, false)
	end
end

local function checkAll()
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			check(player)
		end
	end
end

-- Tells a player who just joined where they are: on a step, or done.
local function greet(player: Player)
	local data = DataService.get(player)
	if data == nil then
		return
	end
	if data.tutorial.done then
		send(player, #Config.Engagement.tutorial.steps, true)
	else
		check(player)
	end
end

--[[
	Nothing to prepare; here so Main treats every service the same way.
]]
function TutorialService.init() end

--[[
	Tells each player their step once their save loads, and checks steps from then on.
]]
function TutorialService.start()
	trove:Add(DataService.profileLoaded:Connect(greet))
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		sent[player] = nil
	end)
	Scheduler.every(STEP_NAME, Config.Engagement.tutorial.checksPerSecond, checkAll)
	trove:Add(function()
		Scheduler.remove(STEP_NAME)
	end)
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			greet(player)
		end
	end
end

--[[
	Ends the player's tutorial because they pressed Skip. Does nothing when it is already over.
	@param player who asked
	@return true when the tutorial is over now; false when their save is not loaded or could not take the change
]]
function TutorialService.skip(player: Player): boolean
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	if data.tutorial.done then
		return true
	end
	return finish(player, "skipped")
end

--[[
	Starts the player's tutorial again from the step their factory is on. For the dev panel's Replay tutorial, which
	empties the factory first.
	@param player who
	@return true when saved; false when their save is not loaded
]]
function TutorialService.reset(player: Player): boolean
	local saved = DataService.mutate(player, "resetTutorial", function(save)
		save.tutorial.done = false
	end)
	if saved then
		sent[player] = nil
		check(player)
	end
	return saved
end

return TutorialService
