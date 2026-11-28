--!strict
-- v006_engagement: version 5 to 6. Adds the parkour best time (never finished), finished goals (none) and the daily
-- streak (never claimed) (ADR 0025). Published: never edit it; add the next version as a new file.
-- Migrations require nothing, so the same file runs in Roblox and in Lune; the shape is `SaveLoad.Migration`.

return {
	from = 5,
	to = 6,
	migrate = function(data: any): any
		data.bonus.parkourBest = 0
		data.goals = { done = {} }
		data.daily = { lastDay = 0, streak = 0 }
		return data
	end,
}
