--!strict
-- Handler for `RequestSaveSettings`: asks SettingsService to save the player's settings (ADR 0033). Settings change
-- nothing but the player's own sound and screen, so there is no ownership, distance or price to check. ServerNet has
-- already checked the payload against `Logic/Settings.rule`, the rate limit and the session.
--
-- State owned: none.
--
-- Usage: registered by `ServerNet.init` from the Handlers index; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local SettingsService = require(script.Parent.Parent.Parent.Services.SettingsService)

return {
	remote = Remotes.RequestSaveSettings,
	handle = function(player: Player, payload: Settings.Settings)
		SettingsService.save(player, payload)
	end,
}
