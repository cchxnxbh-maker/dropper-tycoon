--!strict
-- Handler for `RequestParkourReward`: asks ParkourService for the reward, which checks the character is at the finish and the wait is over (ADR 0024). ServerNet has already checked the payload, the rate limit and the
-- session.
--
-- State owned: none.
--
-- Usage: registered by `ServerNet.init` from the Handlers index; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ParkourService = require(script.Parent.Parent.Parent.Services.ParkourService)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)

return {
	remote = Remotes.RequestParkourReward,
	handle = function(player: Player, _payload: {})
		ParkourService.claim(player)
	end,
}
