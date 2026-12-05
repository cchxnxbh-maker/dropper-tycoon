--!strict
-- v010_settings: version 9 to 10. Adds the settings section (ADR 0033) with every volume full, normal UI size and all
-- effects on, the same values as `Logic/Settings.defaults`. Written out here, because a published migration must
-- never change when the defaults do.
-- Published: never edit it; add the next version as a new file.
-- Migrations require nothing, so the same file runs in Roblox and in Lune; the shape is `SaveLoad.Migration`.

return {
	from = 9,
	to = 10,
	migrate = function(data: any): any
		data.settings = { master = 100, music = 100, sfx = 100, ui = 100, uiScale = 100, reducedEffects = false }
		return data
	end,
}
