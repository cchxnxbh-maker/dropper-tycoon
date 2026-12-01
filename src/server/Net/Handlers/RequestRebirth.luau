--!strict
-- Handler for `RequestRebirth`: asks PrestigeService to rebirth the player (ADR 0028), which checks the cycle has
-- earned enough. ServerNet has already checked the payload, the rate limit and the session.
--
-- State owned: none.
--
-- Usage: registered by `ServerNet.init` from the Handlers index; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PrestigeService = require(script.Parent.Parent.Parent.Services.PrestigeService)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)

return {
	remote = Remotes.RequestRebirth,
	handle = function(player: Player, _payload: {})
		PrestigeService.tryRebirth(player)
	end,
}
