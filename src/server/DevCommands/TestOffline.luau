--!strict
-- Dev command TestOffline: pays offline earnings as if the player had been away `Economy.offline.devAwaySeconds`, so
-- the welcome-back screen can be seen without leaving (ADR 0029). Works only in Studio and on the Dev place, never on
-- Live.
--
-- State owned: none. Pays through OfflineService.
--
-- Usage: run by `DevService.run(player, "TestOffline")`; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local OfflineService = require(script.Parent.Parent.Services.OfflineService)

return {
	run = function(player: Player): boolean
		-- The experience owner sees the panel on Live too; free cash must never exist there.
		if not RunService:IsStudio() and game.PlaceId ~= Config.Build.devPlaceId then
			return false
		end
		return OfflineService.test(player)
	end,
}
