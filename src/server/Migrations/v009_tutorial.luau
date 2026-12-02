--!strict
-- v009_tutorial: version 8 to 9. Adds the tutorial section (ADR 0030). A player who already owns a machine or has
-- rebirthed knows the game, so their tutorial starts done; a player with an empty factory and no rebirths gets it.
-- Published: never edit it; add the next version as a new file.
-- Migrations require nothing, so the same file runs in Roblox and in Lune; the shape is `SaveLoad.Migration`.

return {
	from = 8,
	to = 9,
	migrate = function(data: any): any
		local built = false
		for _, isOwned in data.factory.owned do
			built = built or isOwned == true
		end
		local reborn = data.prestige.rebirths > 0
		data.tutorial = { done = built or reborn }
		return data
	end,
}
