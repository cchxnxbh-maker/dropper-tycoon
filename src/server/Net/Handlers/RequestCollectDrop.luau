--!strict
-- Handler for `RequestCollectDrop`: passes the drop number to BonusService, which checks the drop is the player's, still there and within reach (ADR 0024). ServerNet has already checked the payload, the rate limit and the
-- session.
--
-- State owned: none.
--
-- Usage: registered by `ServerNet.init` from the Handlers index; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BonusService = require(script.Parent.Parent.Parent.Services.BonusService)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)

return {
	remote = Remotes.RequestCollectDrop,
	handle = function(player: Player, payload: { dropId: number })
		BonusService.collectDrop(player, payload.dropId)
	end,
}
