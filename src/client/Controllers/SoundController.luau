--!strict
-- SoundController: every sound and the music (plan section 4.6, ADR 0032). Sounds are rows in `Config/Audio.luau`,
-- played by name; their IDs live only in `Config/Assets.luau`, so the whole soundscape swaps without touching code.
--
-- Each row gets a small pool of Sound instances, one per copy it may play at once, in its sound group (Music, SFX or
-- UI, under Master). `Logic/AudioGate` applies each row's rate and concurrency caps before a copy starts. A row with a
-- `range` plays in the world from a pooled attachment; the rest play flat. All of it is local to this client.
--
-- It plays: ore landing near each dropper, purchases, perks, rewards (daily, offline pay, a new best climb, the
-- parkour prize), a goal done (a fanfare), a rebirth, cash drops picked up, the boost starting, a climb finished, every button click, and a
-- refusal for too little cash or points. EffectsController asks it for the purchase and golden-item sounds.
--
-- State owned: the sound groups, the pools, the gate, the playing track and the last factory step checked for drops.
--
-- Usage:
--     SoundController.init()                 -- before any controller that plays sounds
--     SoundController.play("Golden", position)
--     SoundController.setVolume("Music", 0.2)

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioGate = require(Shared:WaitForChild("Logic"):WaitForChild("AudioGate"))
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Config = require(Shared:WaitForChild("Config"))
local FactoryLayout = require(Shared:WaitForChild("Logic"):WaitForChild("FactoryLayout"))
local FactoryMirror = require(script.Parent.Parent.Net.FactoryMirror)
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))
local Log = require(Shared:WaitForChild("Util"):WaitForChild("Log"))
local OwnPlot = require(script.Parent.Parent.Net.OwnPlot)
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Rng = require(Shared:WaitForChild("Logic"):WaitForChild("Rng"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Types = require(Shared:WaitForChild("Types"):WaitForChild("Config"))

local SoundController = {}

-- Ore is dropped a little above the belt, so its sound starts there.
local DROP_HEIGHT = 3 -- const: studs above the belt top, a placement fact

type Pool = { sounds: { Sound }, spots: { Attachment }, next: number }

local trove = Trove.new()
local gate = AudioGate.new()
local master: SoundGroup
local groups: { [string]: SoundGroup } = {}
local pools: { [string]: Pool } = {}
local track: Sound? = nil
local rng: Rng.Generator
local lastDropTick: number? = nil
-- Reused every check, so looking for drops allocates nothing.
local dropped: { number } = {}

local function makeGroup(name: string, volume: number, parent: Instance): SoundGroup
	local group = trove:Add(Instance.new("SoundGroup"))
	group.Name = name
	group.Volume = volume
	group.Parent = parent
	return group
end

local function makePool(name: string, row: Types.SoundRow): Pool
	local pool: Pool = { sounds = {}, spots = {}, next = 1 }
	for index = 1, row.playing do
		local sound = trove:Add(Instance.new("Sound"))
		sound.Name = name
		sound.SoundId = Config.Assets.Sounds[row.asset]
		sound.Volume = row.volume
		sound.SoundGroup = groups[row.group]
		if row.range then
			local spot = trove:Add(Instance.new("Attachment"))
			spot.Name = `Sound{name}{index}`
			spot.Parent = Workspace.Terrain
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMaxDistance = row.range
			sound.Parent = spot
			pool.spots[index] = spot
		else
			sound.Parent = SoundService
		end
		pool.sounds[index] = sound
	end
	return pool
end

--[[
	Plays a sound by its row name in `Config.Audio.sounds`, if its caps allow.
	@param name the row, such as "Purchase"
	@param position where in the world it is heard from, for a row with a `range`; ignored for the rest
	@return true when a copy started; false when a cap held it back
	@error when there is no such row
]]
function SoundController.play(name: string, position: Vector3?): boolean
	local row = Config.Audio.sounds[name]
	local pool = pools[name]
	assert(row ~= nil and pool ~= nil, `SoundController: no sound row named {name}`)
	local index = pool.next
	local sound = pool.sounds[index]
	local speed = row.speed * (1 + row.jitter * (rng:nextNumber() * 2 - 1))
	if not AudioGate.try(gate, name, row, os.clock(), sound.TimeLength / speed) then
		return false
	end
	pool.next = index % #pool.sounds + 1
	local spot = pool.spots[index]
	if spot then
		if position == nil then
			-- A world sound with nowhere to be heard from would play at the map's origin.
			return false
		end
		spot.WorldPosition = position
	end
	sound.PlaybackSpeed = speed
	sound.TimePosition = 0
	sound:Play()
	return true
end

--[[
	Starts a looping music track, stopping the one before. Starting the track already playing does nothing.
	@param name the track in `Config.Audio.music`, such as "Tier1"
	@error when there is no such track
]]
function SoundController.music(name: string)
	local row = Config.Audio.music[name]
	assert(row ~= nil, `SoundController: no music named {name}`)
	if track and track.Name == name then
		return
	end
	if track then
		trove:Remove(track)
	end
	local made = trove:Add(Instance.new("Sound"))
	made.Name = name
	made.SoundId = Config.Assets.Music[row.asset]
	made.Volume = row.volume
	made.Looped = true
	made.SoundGroup = groups.Music
	made.Parent = SoundService
	made:Play()
	track = made
end

--[[
	Sets a group's volume, for the settings screen.
	@param group "Master" or a group in `Config.Audio.groups`
	@param volume 0 to 1 times the group's configured volume; clamped
]]
function SoundController.setVolume(group: string, volume: number)
	local share = math.clamp(volume, 0, 1)
	if group == "Master" then
		master.Volume = Config.Audio.master * share
	elseif groups[group] then
		groups[group].Volume = Config.Audio.groups[group] * share
	end
end

-- Plays OreDrop over each dropper that made an item since the last check.
local function checkDrops()
	local sim = FactoryMirror.sim()
	local pivot = OwnPlot.pivot()
	if sim == nil or pivot == nil then
		lastDropTick = nil
		return
	end
	local now = FactoryMirror.tickAt(Workspace:GetServerTimeNow())
	local from = lastDropTick
	lastDropTick = now
	if from == nil then
		return
	end
	for index = 1, FactorySim.droppedBetween(sim, from, now, dropped) do
		local x, y, z = FactoryLayout.beltPoint(Config.Factory, sim.droppers[dropped[index]].at)
		SoundController.play("OreDrop", (pivot * CFrame.new(x, y + DROP_HEIGHT, z)).Position)
	end
end

-- Every button clicks. Widgets stay free of sound; this watches the player's screens instead.
local function watchButtons()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function bind(item: Instance)
		if item:IsA("GuiButton") then
			local own = trove:Extend()
			own:Connect(item.Activated, function()
				SoundController.play("Click")
			end)
			own:Connect(item.Destroying, function()
				trove:Remove(own)
			end)
		end
	end
	for _, item in gui:GetDescendants() do
		bind(item)
	end
	trove:Connect(gui.DescendantAdded, bind)
end

-- Loads every sound and the music up front, and names any that failed, so a missing or private sound shows in the
-- output as its row instead of a bare asset ID.
local function preload()
	local items: { Instance } = {}
	for _, pool in pools do
		table.insert(items, pool.sounds[1])
	end
	if track then
		table.insert(items, track)
	end
	ContentProvider:PreloadAsync(items, function(assetId: string, status: Enum.AssetFetchStatus)
		if status ~= Enum.AssetFetchStatus.Success then
			Log.warn("Sound", "a sound failed to load; replace its ID in Config/Assets.luau", {
				asset = assetId,
				status = status.Name,
			})
		end
	end)
end

--[[
	Makes the sound groups and a pool for every sound row.
]]
function SoundController.init()
	rng = Rng.new(Players.LocalPlayer.UserId, "Audio")
	master = makeGroup("Master", Config.Audio.master, SoundService)
	local names: { string } = {}
	for name in Config.Audio.groups do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		groups[name] = makeGroup(name, Config.Audio.groups[name], master)
	end
	names = {}
	for name in Config.Audio.sounds do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		pools[name] = makePool(name, Config.Audio.sounds[name])
	end
end

--[[
	Starts the music and plays sounds for what happens from now on.
]]
function SoundController.start()
	SoundController.music(Config.Audio.startMusic)
	local function reward()
		SoundController.play("Reward")
	end
	trove:Add(ClientNet.on(Remotes.GoalDone, function()
		SoundController.play("Goal")
	end))
	trove:Add(ClientNet.on(Remotes.DailyPaid, reward))
	trove:Add(ClientNet.on(Remotes.OfflinePaid, reward))
	trove:Add(ClientNet.on(Remotes.ParkourClimbed, function(payload: { time: number, best: boolean })
		SoundController.play(if payload.best then "Reward" else "Climb")
	end))
	trove:Add(ClientNet.on(Remotes.BonusPaid, function(payload: { kind: string, amount: number })
		if payload.kind == "drop" then
			SoundController.play("CashPickup")
		elseif payload.kind == "boost" then
			SoundController.play("Boost")
		else
			reward()
		end
	end))
	trove:Add(ClientNet.on(Remotes.Reborn, function()
		SoundController.play("Rebirth")
	end))
	trove:Add(ClientNet.on(Remotes.PerkBought, function()
		SoundController.play("Perk")
	end))
	trove:Add(ClientNet.on(Remotes.PurchaseRefused, function(payload: { reason: string })
		if payload.reason == "notEnoughCash" then
			SoundController.play("Denied")
		end
	end))
	trove:Add(ClientNet.on(Remotes.PerkRefused, function(payload: { reason: string })
		if payload.reason == "notEnoughPoints" then
			SoundController.play("Denied")
		end
	end))
	Scheduler.every("OreDropSound", Config.Audio.dropChecksPerSecond, checkDrops)
	trove:Add(function()
		Scheduler.remove("OreDropSound")
	end)
	task.spawn(watchButtons)
	task.spawn(preload)
end

return SoundController
