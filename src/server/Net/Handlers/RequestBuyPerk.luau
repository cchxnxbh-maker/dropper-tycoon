--!strict
-- Handler for `RequestBuyPerk`: passes the perk ID to PrestigeService, which checks the perk, its requirement and the
-- points (ADR 0028). ServerNet has already checked the payload, the rate limit and the session.
--
-- State owned: none.
--
-- Usage: registered by `ServerNet.init` from the Handlers index; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PrestigeService = require(script.Parent.Parent.Parent.Services.PrestigeService)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)

return {
	remote = Remotes.RequestBuyPerk,
	handle = function(player: Player, payload: { perkId: string })
		PrestigeService.tryBuyPerk(player, payload.perkId)
	end,
}
