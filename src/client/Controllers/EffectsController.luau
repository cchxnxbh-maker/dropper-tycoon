--!strict
-- EffectsController: the feedback that makes progress feel good (ADR 0025). Every purchase, machine or level, plays a
-- sound, throws a burst of particles at the player's feet and gives the camera a short shake. And once a second a "+$"
-- floats up from the collector with the cash that arrived, worked out from the client's copy of the factory, with a
-- ping when a golden item is in it. Sounds play through SoundController (ADR 0032). All of it is local and never
-- touches cash. With reduced effects on (ADR 0033) the purchase keeps its sound but loses the burst and the shake, and
-- no cash floats up.
--
-- State owned: the folder the floating labels live in, and the shake in progress.
--
-- Usage, in Main:
--     EffectsController.init()
--     EffectsController.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CashPop = require(script.Parent.Parent.Views.CashPop)
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local FactoryLayout = require(Shared:WaitForChild("Logic"):WaitForChild("FactoryLayout"))
local FactoryMirror = require(script.Parent.Parent.Net.FactoryMirror)
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))
local NumberFormat = require(Shared:WaitForChild("Logic"):WaitForChild("NumberFormat"))
local OwnPlot = require(script.Parent.Parent.Net.OwnPlot)
local ParticleBurst = require(script.Parent.Parent.Views.ParticleBurst)
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local SettingsController = require(script.Parent.SettingsController)
local SoundController = require(script.Parent.SoundController)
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

local trove = Trove.new()
local folder: Folder
local shakeUntil = 0
local previous: ClientStore.Factory? = nil
local lastPopTick: number? = nil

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
	SoundController.play("Purchase")
	if SettingsController.reducedEffects() then
		return
	end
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
	if earned <= 0 or SettingsController.reducedEffects() then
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
	local at = (pivot * CFrame.new(x, top, z)).Position
	if golden then
		SoundController.play("Golden", at)
	end
	CashPop.show(
		folder,
		at,
		Text.format(Config.Strings.Effects.pop, { amount = NumberFormat.cash(earned) }),
		color,
		effects.popRise,
		effects.popSeconds
	)
end

--[[
	Makes the folder effects live in.
]]
function EffectsController.init()
	folder = trove:Add(Instance.new("Folder"))
	folder.Name = "Effects"
	folder.Parent = Workspace
end

--[[
	Plays purchase effects, the shake and the floating cash from now on.
]]
function EffectsController.start()
	trove:Add(ClientStore.changed("factory", onFactory))
	Scheduler.onRender("CameraShake", shake)
	Scheduler.every("CashPop", 1 / Config.Engagement.effects.popSeconds, pop)
	trove:Add(function()
		Scheduler.remove("CameraShake")
		Scheduler.remove("CashPop")
	end)
end

return EffectsController
