--!strict
-- v005_bonuses: version 4 to 5. Adds the bonus section with the parkour reward never claimed (ADR 0024). Published:
-- never edit it; add the next version as a new file.
-- Migrations require nothing, so the same file runs in Roblox and in Lune; the shape is `SaveLoad.Migration`.

return {
	from = 4,
	to = 5,
	migrate = function(data: any): any
		data.bonus = { parkourClaimedAt = 0 }
		return data
	end,
}
