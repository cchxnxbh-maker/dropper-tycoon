--!strict
-- Settings: the player's settings and the rules for them (M2 feature 6, ADR 0033). Four volumes, one per sound group,
-- the UI size and reduced effects. The same rule checks the save (`SaveSchema`) and the client's save request
-- (`Network/Remotes`), so a value the save would refuse never reaches it.
--
-- Values are whole percentages: a volume of 70 plays the group at 70% of its configured volume, and a UI size of 110
-- draws the screens 10% bigger. The save keeps any size from 50 to 200; the screen offers the steps in
-- `Config.Settings.uiScales`, so a later change of steps never breaks a save.
--
-- Pure Luau: no Roblox APIs, so Lune tests it. Exploiters can read it; it holds no secrets.
--
-- State owned: none.
--
-- Usage:
--     local fresh = Settings.defaults()
--     local volume = Settings.snapVolume(0.73, 5) -- 75
--     local size = Settings.stepScale(100, { 80, 90, 100, 110, 120 }, 1) -- 110

local Validate = require("./Validate")

export type Settings = {
	master: number,
	music: number,
	sfx: number,
	ui: number,
	uiScale: number,
	reducedEffects: boolean,
}

local Settings = {}

-- The volume settings in the order the screen lists them, each with the sound group it sets.
Settings.VOLUMES = table.freeze({
	table.freeze({ key = "master", group = "Master" }),
	table.freeze({ key = "music", group = "Music" }),
	table.freeze({ key = "sfx", group = "SFX" }),
	table.freeze({ key = "ui", group = "UI" }),
})

local FULL = 100 -- const: a percentage, the top of every volume and the normal UI size
local SCALE_MIN = 50 -- const: the smallest UI size a save may hold, in percent; wider than any step offered
local SCALE_MAX = 200 -- const: the largest UI size a save may hold, in percent; wider than any step offered

local volume = Validate.number({ integer = true, min = 0, max = FULL })

Settings.rule = Validate.record({
	master = volume,
	music = volume,
	sfx = volume,
	ui = volume,
	uiScale = Validate.number({ integer = true, min = SCALE_MIN, max = SCALE_MAX }),
	reducedEffects = Validate.boolean(),
})

--[[
	A new player's settings: every volume full, normal size, all effects. Migration v010 writes the same values.
	@return a new table the caller may change
]]
function Settings.defaults(): Settings
	return { master = FULL, music = FULL, sfx = FULL, ui = FULL, uiScale = FULL, reducedEffects = false }
end

--[[
	A copy holding only the settings fields, so a table from the network or a save can be stored as it is.
	@param from settings that passed `Settings.rule`
	@return a new table
]]
function Settings.copy(from: Settings): Settings
	return {
		master = from.master,
		music = from.music,
		sfx = from.sfx,
		ui = from.ui,
		uiScale = from.uiScale,
		reducedEffects = from.reducedEffects,
	}
end

--[[
	Whether two sets of settings are the same.
]]
function Settings.same(a: Settings, b: Settings): boolean
	return a.master == b.master
		and a.music == b.music
		and a.sfx == b.sfx
		and a.ui == b.ui
		and a.uiScale == b.uiScale
		and a.reducedEffects == b.reducedEffects
end

--[[
	Turns a point along a volume slider into a volume.
	@param fraction how far along, 0 to 1; clamped
	@param step the volume snaps to a multiple of this many percent
	@return a whole percentage from 0 to 100
]]
function Settings.snapVolume(fraction: number, step: number): number
	local raw = math.clamp(fraction, 0, 1) * FULL
	local snapped = math.floor(raw / step + 0.5) * step -- const: rounds to the nearest step
	return math.clamp(snapped, 0, FULL)
end

--[[
	Moves a volume up or down by one step.
	@param value the volume now, 0 to 100
	@param step percent per press
	@param direction 1 for up, -1 for down
	@return the new volume, kept from 0 to 100
]]
function Settings.stepVolume(value: number, step: number, direction: number): number
	return math.clamp(value + step * direction, 0, FULL)
end

-- The index of the step nearest `value`; the smaller step on a tie.
local function nearestIndex(value: number, steps: { number }): number
	local best = 1
	for index, step in steps do
		if math.abs(step - value) < math.abs(steps[best] - value) then
			best = index
		end
	end
	return best
end

--[[
	Moves the UI size to the next step up or down from the step nearest it.
	@param value the size now, in percent; it need not be one of the steps
	@param steps the sizes offered, smallest first
	@param direction 1 for bigger, -1 for smaller, 0 to snap to the nearest step
	@return a size from `steps`; the end step when there is no further one
]]
function Settings.stepScale(value: number, steps: { number }, direction: number): number
	local index = math.clamp(nearestIndex(value, steps) + direction, 1, #steps)
	return steps[index]
end

--[[
	How much to scale one piece of the screen so it still fits. Small pieces get the whole setting; a big panel grows
	only until it fills `room` of the screen, and never shrinks below the setting because of this.
	@param scale the UI size as a factor, such as 1.2
	@param width the piece's width as a share of the screen, 0 to 1
	@param height the piece's height as a share of the screen
	@param room the largest share of the screen a piece may cover, such as 0.98
	@return the factor to draw it at
]]
function Settings.fit(scale: number, width: number, height: number, room: number): number
	local largest = math.max(width, height)
	if scale <= 1 or largest <= 0 then
		return scale
	end
	return math.max(1, math.min(scale, room / largest))
end

return Settings
