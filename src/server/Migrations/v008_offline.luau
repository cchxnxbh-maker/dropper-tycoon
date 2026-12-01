--!strict
-- v008_offline: version 7 to 8. Adds the offline section with `lastSeen` 0, which pays nothing: the time since the last
-- join includes time spent playing, so it cannot tell how long the player was away (ADR 0029). Published: never edit
-- it; add the next version as a new file.
-- Migrations require nothing, so the same file runs in Roblox and in Lune; the shape is `SaveLoad.Migration`.

return {
	from = 7,
	to = 8,
	migrate = function(data: any): any
		data.offline = { lastSeen = 0 }
		return data
	end,
}
