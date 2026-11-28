--!strict
-- Handler for `RequestBoostClick`: counts a click on the boost meter (ADR 0024). ServerNet has already checked the payload, the rate limit and the
-- session.
--
-- State owned: none.
--
-- Usage: registered by `ServerNet.init` from the Handlers index; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BonusService = require(script.Parent.Parent.Parent.Services.BonusService)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)

return {
	remote = Remotes.RequestBoostClick,
	handle = function(player: Player, _payload: {})
		BonusService.click(player)
	end,
}
