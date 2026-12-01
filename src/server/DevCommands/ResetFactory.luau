--!strict
-- Dev command ResetFactory: takes every machine away, sets cash to 0, forgets the goals done and the daily streak, so
-- the start of the game can be played again (task 12, ADR 0025). The save keeps everything else, the parkour best
-- among it. Works only in Studio and on the Dev place, never on Live.
--
-- State owned: none. Asks the services that own the machines, cash, goals and streak.
--
-- Usage: run by `DevService.run(player, "ResetFactory")`; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyService = require(script.Parent.Parent.Services.DailyService)
local EconomyService = require(script.Parent.Parent.Services.EconomyService)
local GoalService = require(script.Parent.Parent.Services.GoalService)
local PurchaseService = require(script.Parent.Parent.Services.PurchaseService)

return {
	run = function(player: Player): boolean
		-- The experience owner sees the panel on Live too; a real player's progress must never be wiped there.
		if not RunService:IsStudio() and game.PlaceId ~= Config.Build.devPlaceId then
			return false
		end
		local machines = PurchaseService.clear(player, "devReset")
		local cash = EconomyService.reset(player)
		local goals = GoalService.reset(player)
		local daily = DailyService.reset(player)
		return machines and cash and goals and daily
	end,
}
