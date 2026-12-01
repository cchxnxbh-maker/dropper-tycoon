--!strict
-- Dev command ResetPrestige: forgets every prestige point, perk and rebirth, so the perk shop can be tested from the
-- start (ADR 0028). Cash and machines stay. Works only in Studio and on the Dev place, never on Live.
--
-- State owned: none. Asks PrestigeService, which owns the prestige save section.
--
-- Usage: run by `DevService.run(player, "ResetPrestige")`; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PrestigeService = require(script.Parent.Parent.Services.PrestigeService)

return {
	run = function(player: Player): boolean
		-- The experience owner sees the panel on Live too; a real player's progress must never be wiped there.
		if not RunService:IsStudio() and game.PlaceId ~= Config.Build.devPlaceId then
			return false
		end
		return PrestigeService.reset(player)
	end,
}
