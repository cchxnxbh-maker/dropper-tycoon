--!strict
-- Settings: how the settings screen behaves (M2 feature 6, ADR 0033). The player's own values are saved per player
-- (`Logic/Settings`); this file holds only the steps the screen offers and how often it saves.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local steps = Config.Settings.uiScales

local Types = require("../Types/Config")

local Settings: Types.Settings = {
	-- A volume slider snaps to multiples of this many percent.
	volumeStep = 5,
	-- The UI sizes the screen offers, in percent, smallest first. A big panel grows only until it nearly fills the
	-- screen (`screenRoom`). 120% is the largest at which the Rebirth, Boost and Settings buttons still sit side by side.
	uiScales = { 80, 90, 100, 110, 120 },
	-- The largest share of the screen's width or height one panel may cover once the UI size is applied.
	screenRoom = 0.96,
	-- Changed settings are sent to the server at most once this many seconds, after the player lets go of a slider.
	saveSeconds = 1.5,
}

return Settings
