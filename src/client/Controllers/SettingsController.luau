--!strict
-- SettingsController: runs the settings screen and applies the player's settings (ADR 0033). It holds the live copy of
-- the settings on this client: the server's copy arrives once on join (`SettingsState`), and from then on every change
-- applies at once here and is sent to the server for saving, at most once every `Config.Settings.saveSeconds` and never
-- while a slider is held.
--
-- What each setting does:
--   - the four volumes scale their sound groups through `SoundController.setVolume`;
--   - the menu size puts a UIScale in every top-level piece of every screen, so each grows round its own anchor; a big
--     panel grows only until it nearly fills the screen (`Logic/Settings.fit`);
--   - reduced effects is read by EffectsController through `reducedEffects()`.
--
-- State owned: the live settings, whether they changed since the last save, the settings ScreenGui and view.
--
-- Usage, in Main after SoundController.init:
--     SettingsController.init()
--     SettingsController.start()
-- From another controller:
--     if not SettingsController.reducedEffects() then ... end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbuseCases = require(Shared:WaitForChild("Network"):WaitForChild("AbuseCases"))
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Settings = require(Shared:WaitForChild("Logic"):WaitForChild("Settings"))
local SettingsScreen = require(script.Parent.Parent.UI.Screens.Settings)
local SoundController = require(script.Parent.SoundController)
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

local SettingsController = {}

local PERCENT = 100 -- const: a percentage to a share
local SCALE_NAME = "SettingsScale" -- const: the name of the UIScale this module adds, so it finds its own again
-- Screens Roblox itself puts in PlayerGui, such as the phone thumbstick; the menu size leaves them alone.
local ROBLOX_SCREENS = table.freeze({ TouchGui = true, Freecam = true }) -- const: names Roblox gives its own screens

local trove = Trove.new()
local current: Settings.Settings = Settings.defaults()
local dirty = false
local holding = false
local view: SettingsScreen.View

local function keysOf(): { string }
	local keys: { string } = {}
	for _, slider in Settings.VOLUMES do
		table.insert(keys, slider.key)
	end
	return keys
end

local function volumeOf(key: string): number
	return (current :: any)[key]
end

local function applyVolumes()
	for _, slider in Settings.VOLUMES do
		SoundController.setVolume(slider.group, volumeOf(slider.key) / PERCENT)
	end
end

-- Sizes one top-level piece of a screen.
local function scalePiece(piece: Instance)
	if not piece:IsA("GuiObject") then
		return
	end
	local scale = piece:FindFirstChild(SCALE_NAME)
	if scale == nil then
		local made = Instance.new("UIScale")
		made.Name = SCALE_NAME
		made.Parent = piece
		scale = made
	end
	local size = piece.Size
	local factor = Settings.fit(current.uiScale / PERCENT, size.X.Scale, size.Y.Scale, Config.Settings.screenRoom);
	(scale :: UIScale).Scale = factor
end

local function ours(gui: Instance): boolean
	return gui:IsA("ScreenGui") and not ROBLOX_SCREENS[gui.Name]
end

local function applyScale()
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if playerGui == nil then
		return
	end
	for _, gui in playerGui:GetChildren() do
		if ours(gui) then
			for _, piece in gui:GetChildren() do
				scalePiece(piece)
			end
		end
	end
end

-- Sizes every screen made from now on, and every piece added to one.
local function watchScreens()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function bind(gui: Instance)
		if not ours(gui) then
			return
		end
		local own = trove:Extend()
		own:Connect((gui :: ScreenGui).ChildAdded, scalePiece)
		own:Connect(gui.Destroying, function()
			trove:Remove(own)
		end)
		for _, piece in gui:GetChildren() do
			scalePiece(piece)
		end
	end
	for _, gui in playerGui:GetChildren() do
		bind(gui)
	end
	trove:Connect(playerGui.ChildAdded, bind)
end

local function refresh()
	local strings = Config.Strings.Settings
	for _, slider in Settings.VOLUMES do
		local value = volumeOf(slider.key)
		view.setVolume(slider.key, value, Text.format(strings.percent, { value = value }))
	end
	local steps = Config.Settings.uiScales
	view.setScale(
		Text.format(strings.percent, { value = current.uiScale }),
		current.uiScale > steps[1],
		current.uiScale < steps[#steps]
	)
	view.setReduced(if current.reducedEffects then strings.on else strings.off)
end

-- Applies a change the player made and marks it for saving.
local function change(edit: (settings: Settings.Settings) -> ())
	local before = Settings.copy(current)
	edit(current)
	if Settings.same(before, current) then
		return
	end
	dirty = true
	applyVolumes()
	if before.uiScale ~= current.uiScale then
		applyScale()
	end
	refresh()
end

-- While the Studio abuse suite runs, the server counts every request it gets; a save would spoil the count.
local function suiteRunning(): boolean
	return Players.LocalPlayer:GetAttribute(AbuseCases.ATTRIBUTE) == true
end

local function save()
	if dirty and not holding and not suiteRunning() then
		dirty = false
		ClientNet.send(Remotes.RequestSaveSettings, Settings.copy(current))
	end
end

--[[
	Whether the player asked for fewer effects: no camera shake, particle bursts or floating cash.
	@return true when reduced effects is on
]]
function SettingsController.reducedEffects(): boolean
	return current.reducedEffects
end

--[[
	A copy of the settings in use now; the defaults until the server's copy arrives.
	@return a new table
]]
function SettingsController.get(): Settings.Settings
	return Settings.copy(current)
end

--[[
	Nothing to prepare; here so Main treats every controller the same way.
]]
function SettingsController.init() end

--[[
	Builds the screen, applies the saved settings when they arrive, and saves changes from then on.
]]
function SettingsController.start()
	local gui = trove:Add(Instance.new("ScreenGui"))
	gui.Name = "Settings"
	gui.ResetOnSpawn = false
	-- In front of every other screen, the welcome-back screen (10) included.
	gui.DisplayOrder = 20 -- const: draw order among the game's screens
	local mounted = SettingsScreen.mount(gui, keysOf(), Config.Strings.Settings :: { [string]: string })
	view = trove:Add(mounted, "destroy")
	view.setVersion(Text.format(Config.Strings.Settings.version, { version = Config.Build.version }))
	view.onToggle(function()
		view.setOpen(not view.isOpen())
		refresh()
	end)
	view.onSlide(function(key: string, fraction: number)
		holding = true
		change(function(settings)
			(settings :: any)[key] = Settings.snapVolume(fraction, Config.Settings.volumeStep)
		end)
	end)
	view.onRelease(function()
		holding = false
	end)
	view.onStep(function(key: string, direction: number)
		change(function(settings)
			(settings :: any)[key] = Settings.stepVolume(volumeOf(key), Config.Settings.volumeStep, direction)
		end)
	end)
	view.onScale(function(direction: number)
		change(function(settings)
			settings.uiScale = Settings.stepScale(settings.uiScale, Config.Settings.uiScales, direction)
		end)
	end)
	view.onReduced(function()
		change(function(settings)
			settings.reducedEffects = not settings.reducedEffects
		end)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	trove:Add(ClientStore.changed("settings", function(saved: Settings.Settings)
		-- A change the player made before the save arrived wins; it is sent next.
		if not dirty then
			current = Settings.copy(saved)
			applyVolumes()
			applyScale()
			refresh()
		end
	end))
	Scheduler.every("SettingsSave", 1 / Config.Settings.saveSeconds, save)
	trove:Add(function()
		Scheduler.remove("SettingsSave")
	end)
	applyVolumes()
	refresh()
	task.spawn(watchScreens)
end

return SettingsController
