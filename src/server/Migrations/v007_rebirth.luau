--!strict
-- v007_rebirth: version 6 to 7. Adds the cash earned this cycle and in all, both started at the cash the player holds
-- (the least they can have earned), and the prestige section with no points, rebirths or perks (ADR 0028). Published:
-- never edit it; add the next version as a new file.
-- Migrations require nothing, so the same file runs in Roblox and in Lune; the shape is `SaveLoad.Migration`.

return {
	from = 6,
	to = 7,
	migrate = function(data: any): any
		data.economy.earned = data.economy.cash
		data.economy.lifetime = data.economy.cash
		data.prestige = { points = 0, awarded = 0, rebirths = 0, perks = {} }
		return data
	end,
}
