--!strict
-- Handler for `RequestSkipTutorial`: asks TutorialService to mark the player's tutorial done (ADR 0030). Skipping
-- changes nothing but the flag, so there is nothing else to check. ServerNet has already checked the payload, the rate
-- limit and the session.
--
-- State owned: none.
--
-- Usage: registered by `ServerNet.init` from the Handlers index; never called directly.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local TutorialService = require(script.Parent.Parent.Parent.Services.TutorialService)

return {
	remote = Remotes.RequestSkipTutorial,
	handle = function(player: Player, _payload: {})
		TutorialService.skip(player)
	end,
}
