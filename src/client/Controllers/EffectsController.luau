--!strict
-- EffectsController: the feedback that makes progress feel good (ADR 0025). Every purchase, machine or level, plays a
-- sound, throws a burst of particles at the player's feet and gives the camera a short shake. Rewards (a goal, the
-- daily streak, a new best climb) play the reward sound. And once a second a "+$" floats up from the collector with
-- the cash that arrived, worked out from the client's copy of the factory. All of it is local and never touches cash.
--
-- State owned: the two sounds, the folder the floating labels live in, and the shake in progress.
--
-- Usage, in Main:
--     EffectsController.init()
--     EffectsController.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CashPop = require(script.Parent.Parent.Views.CashPop)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local FactoryLayout = require(Shared:WaitForChild("Logic"):WaitForChild("FactoryLayout"))
local FactoryMirror = require(script.Parent.Parent.Net.FactoryMirror)
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))
local NumberFormat = require(Shared:WaitForChild("Logic"):WaitForChild("NumberFormat"))
local OwnPlot = require(script.Parent.Parent.Net.OwnPlot)
local ParticleBurst = require(script.Parent.Parent.Views.ParticleBurst)
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

local EffectsController = {}

-- How long a particle burst's part stays before it is removed; the particles live a little less.
local BURST_SECONDS = 1.5 -- const: particle lifetime plus a margin, not a tuning value
-- A character's root part stands about this far above its feet.
local FEET = Vector3.new(0, 2, 0) -- const: root part height above the feet
-- The shake wobbles at these rates, in radians a second, so it never repeats in a pattern the eye picks up.
local SHAKE_X = 53 -- const: shake wobble rate
local SHAKE_Y = 41 -- const: shake wobble rate
-- The reward sound is the purchase sound played higher until real sounds arrive (Config/Assets).
local REWARD_PITCH = 1.5 -- const: playback speed of the reward sound

local trove = Trove.new()
local folder: Folder
local purchaseSound: Sound
local rewardSound: Sound
local shakeUntil = 0
local previous: ClientStore.Factory? = nil
local lastPopTick: number? = nil

local function sound(id: string, speed: number): Sound
	local made = trove:Add(Instance.new("Sound"))
	made.SoundId = id
	made.PlaybackSpeed = speed
	made.Parent = SoundService
	return made
end

local function rootPart(): BasePart?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- Something new was bought when an ID became owned or a level rose.
local function bought(before: ClientStore.Factory, after: ClientStore.Factory): boolean
	for id, owned in after.owned do
		if owned and not before.owned[id] then
			return true
		end
	end
	for id, level in after.levels do
		if level > (before.levels[id] or 1) then
			return true
		end
	end
	return false
end

local function onFactory(factory: ClientStore.Factory)
	local before = previous
	previous = factory
	-- The first state arrives on join; only later ones are purchases.
	if before == nil or not bought(before, factory) then
		return
	end
	SoundService:PlayLocalSound(purchaseSound)
	local root = rootPart()
	if root then
		local effects = Config.Engagement.effects
		local burst =
			ParticleBurst.emit(folder, root.Position - FEET, Color3.fromHex(effects.particleColor), effects.particles)
		trove:Add(burst)
		task.delay(BURST_SECONDS, function()
			trove:Remove(burst)
		end)
	end
	shakeUntil = os.clock() + Config.Engagement.effects.shakeSeconds
end

local function shake()
	local character = Players.LocalPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil then
		return
	end
	local left = shakeUntil - os.clock()
	if left <= 0 then
		if humanoid.CameraOffset ~= Vector3.zero then
			humanoid.CameraOffset = Vector3.zero
		end
		return
	end
	local effects = Config.Engagement.effects
	local strength = effects.shakeStuds * left / math.max(effects.shakeSeconds, 1e-3) -- const: avoids dividing by zero
	local t = os.clock()
	humanoid.CameraOffset = Vector3.new(math.sin(t * SHAKE_X), math.sin(t * SHAKE_Y), 0) * strength
end

-- Floats the cash that reached the collector since the last pop.
local function pop()
	local sim = FactoryMirror.sim()
	local pivot = OwnPlot.pivot()
	if sim == nil or pivot == nil then
		-- Start counting again once there is a factory, or the first pop would hold everything since step 0.
		lastPopTick = nil
		return
	end
	local now = FactoryMirror.tickAt(Workspace:GetServerTimeNow())
	local from = lastPopTick
	lastPopTick = now
	if from == nil then
		return
	end
	local earned = FactorySim.earnedBetween(sim, from, now)
	if earned <= 0 then
		return
	end
	local bonus: ClientStore.Bonus? = ClientStore.get("bonus")
	if bonus and Workspace:GetServerTimeNow() < bonus.boostUntil then
		earned *= bonus.boost
	end
	local effects = Config.Engagement.effects
	local x, z, top = FactoryLayout.collectorPoint(Config.Factory)
	-- More than a second's average means a golden item arrived: show it in gold.
	local golden = earned > sim.incomeRate * effects.popSeconds * 2
	local color = Color3.fromHex(if golden then Config.Factory.colors.golden else Config.Factory.colors.pad)
	CashPop.show(
		folder,
		(pivot * CFrame.new(x, top, z)).Position,
		Text.format(Config.Strings.Effects.pop, { amount = NumberFormat.cash(earned) }),
		color,
		effects.popRise,
		effects.popSeconds
	)
end

--[[
	Makes the folder effects live in, and the sounds.
]]
function EffectsController.init()
	folder = trove:Add(Instance.new("Folder"))
	folder.Name = "Effects"
	folder.Parent = Workspace
	purchaseSound = sound(Config.Assets.Sounds.purchase, 1)
	rewardSound = sound(Config.Assets.Sounds.reward, REWARD_PITCH)
end

--[[
	Plays purchase effects, reward sounds, the shake and the floating cash from now on.
]]
function EffectsController.start()
	trove:Add(ClientStore.changed("factory", onFactory))
	local function reward()
		SoundService:PlayLocalSound(rewardSound)
	end
	trove:Add(ClientNet.on(Remotes.GoalDone, reward))
	trove:Add(ClientNet.on(Remotes.DailyPaid, reward))
	trove:Add(ClientNet.on(Remotes.OfflinePaid, reward))
	trove:Add(ClientNet.on(Remotes.ParkourClimbed, function(payload: { time: number, best: boolean })
		if payload.best then
			reward()
		end
	end))
	Scheduler.onRender("CameraShake", shake)
	Scheduler.every("CashPop", 1 / Config.Engagement.effects.popSeconds, pop)
	trove:Add(function()
		Scheduler.remove("CameraShake")
		Scheduler.remove("CashPop")
	end)
end

return EffectsController
