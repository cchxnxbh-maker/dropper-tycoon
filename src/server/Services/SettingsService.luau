--!strict
-- SettingsService: keeps each player's settings in their save (ADR 0033). When a save loads it sends the settings to
-- the client, which applies them and from then on holds the live copy; when the player changes them, the client sends
-- all of them and this saves them. Settings change no cash, score or world state, so the only check is the payload
-- rule ServerNet already ran (`Logic/Settings.rule`), and the save's own rule again inside DataService.mutate.
--
-- State owned: the `settings` section of every save (through DataService.mutate).
--
-- Usage, in Main:
--     SettingsService.init()
--     SettingsService.start()
-- From the RequestSaveSettings handler:
--     SettingsService.save(player, payload)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local Trove = require(ReplicatedStorage.Packages.Trove)

local SettingsService = {}

local trove = Trove.new()

local function greet(player: Player)
	local data = DataService.get(player)
	if data then
		ServerNet.send(player, Remotes.SettingsState, Settings.copy(data.settings))
	end
end

--[[
	Nothing to prepare; here so Main treats every service the same way.
]]
function SettingsService.init() end

--[[
	Sends each player their settings once their save loads.
]]
function SettingsService.start()
	trove:Add(DataService.profileLoaded:Connect(greet))
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			greet(player)
		end
	end
end

--[[
	The player's saved settings.
	@param player who
	@return a copy; nil when their save is not loaded
]]
function SettingsService.get(player: Player): Settings.Settings?
	local data = DataService.get(player)
	return if data then Settings.copy(data.settings) else nil
end

--[[
	Saves the player's settings. Saving the same settings again writes nothing.
	@param player who
	@param settings every setting, already checked against `Settings.rule`
	@return true when the save holds them now; false when the save is not loaded or refused them
]]
function SettingsService.save(player: Player, settings: Settings.Settings): boolean
	local data = DataService.get(player)
	if data == nil then
		return false
	end
	if Settings.same(data.settings, settings) then
		return true
	end
	local fresh = Settings.copy(settings)
	return DataService.mutate(player, "settings", function(save)
		save.settings = fresh
	end)
end

return SettingsService
