--!strict
-- Dev command ReplayTutorial: empties the factory, sets cash to 0, forgets the goals done and the daily streak, and
-- starts the new-player tutorial again (ADR 0030), so the first minutes can be played as a new player sees them. The
-- save keeps everything else. Works only in Studio and on the Dev place, never on Live.
--
-- State owned: none. Asks the services that own the machines, cash, goals, streak and tutorial.
--
-- Usage: run by `DevService.run(player, "ReplayTutorial")`; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyService = require(script.Parent.Parent.Services.DailyService)
local EconomyService = require(script.Parent.Parent.Services.EconomyService)
local GoalService = require(script.Parent.Parent.Services.GoalService)
local PurchaseService = require(script.Parent.Parent.Services.PurchaseService)
local TutorialService = require(script.Parent.Parent.Services.TutorialService)

return {
	run = function(player: Player): boolean
		-- The experience owner sees the panel on Live too; a real player's progress must never be wiped there.
		if not RunService:IsStudio() and game.PlaceId ~= Config.Build.devPlaceId then
			return false
		end
		local machines = PurchaseService.clear(player, "devReplayTutorial")
		local cash = EconomyService.reset(player)
		local goals = GoalService.reset(player)
		local daily = DailyService.reset(player)
		local tutorial = TutorialService.reset(player)
		return machines and cash and goals and daily and tutorial
	end,
}
