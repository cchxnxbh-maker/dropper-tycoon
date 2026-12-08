--!strict
-- BonusController: the things in the world the player can touch for a bonus (ADR 0024). Touching one of their own cash
-- drops asks the server to take it, and reaching the finish platform at the top of the parkour course tells the
-- server, which stops the climb timer and pays the reward when it is ready. Other players' drops are hidden for this player. The player's own drop glows through the
-- machines so it can be found from anywhere on the plot, and spins as a gold coin (`Views/CashCoin`, ADR 0034), and walking within `Bonus.drops.reach` of it takes it too, so
-- a drop that lands inside a machine can still be picked up. The server decides; this only asks.
--
-- Streaming-safe: drops and the finish are bound when they stream in and dropped when they leave.
--
-- State owned: one touch connection and glow per bound part, the player's own drops, and when the parkour reward was
-- last asked for.
--
-- Usage, in Main:
--     BonusController.init()
--     BonusController.start()

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbuseCases = require(Shared:WaitForChild("Network"):WaitForChild("AbuseCases"))
local CashCoin = require(script.Parent.Parent.Views.CashCoin)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local SettingsController = require(script.Parent.SettingsController)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local WorldKeys = require(Shared:WaitForChild("Util"):WaitForChild("WorldKeys"))

local BonusController = {}

-- A touch fires many times while a character stands on a part; asking more than once a second is pointless.
local ASK_GAP_SECONDS = 1 -- const: how often one touch may ask again, not a tuning value
-- How often the character's distance to its drops is checked.
local REACH_CHECKS_PER_SECOND = 4 -- const: how often drop reach is looked at, not a tuning value

local trove = Trove.new()
local bound: { [Instance]: typeof(Trove.new()) } = {}
local lastFinishAsk = -math.huge
-- The player's own drops that are streamed in, and the function that asks for each one once.
local ownDrops: { [BasePart]: () -> () } = {}
-- The player's own drops drawn as spinning coins (ADR 0034).
local coins: { [BasePart]: CashCoin.View } = {}

local function touchedByMe(hit: BasePart): boolean
	local character = Players.LocalPlayer.Character
	-- While the Studio abuse suite runs, the server counts every request it gets; a bonus request would spoil it.
	return character ~= nil
		and hit:IsDescendantOf(character)
		and Players.LocalPlayer:GetAttribute(AbuseCases.ATTRIBUTE) ~= true
end

local function unbind(part: Instance)
	if part:IsA("BasePart") then
		ownDrops[part] = nil
		coins[part] = nil
	end
	local own = bound[part]
	if own then
		own:Destroy()
		bound[part] = nil
	end
end

local function bindDrop(part: Instance)
	unbind(part)
	local id = part:GetAttribute(WorldKeys.Attributes.DropId)
	if not part:IsA("BasePart") or type(id) ~= "number" then
		return
	end
	local own = Trove.new()
	bound[part] = own
	if part:GetAttribute(WorldKeys.Attributes.OwnerUserId) ~= Players.LocalPlayer.UserId then
		-- Someone else's drop. Changes made here stay on this client.
		part.LocalTransparencyModifier = 1
		for _, light in part:GetChildren() do
			if light:IsA("Light") then
				light.Enabled = false
			end
		end
		return
	end
	local asked = false
	local function take()
		if not asked and Players.LocalPlayer:GetAttribute(AbuseCases.ATTRIBUTE) ~= true then
			asked = true
			ClientNet.send(Remotes.RequestCollectDrop, { dropId = id })
		end
	end
	ownDrops[part] = take
	coins[part] = own:Add(CashCoin.mount(part), "destroy")
	local glow = own:Add(Instance.new("Highlight"))
	glow.FillColor = part.Color
	glow.OutlineColor = Color3.new(1, 1, 1)
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Adornee = part
	glow.Parent = part
	own:Connect(part.Touched, function(hit: BasePart)
		if touchedByMe(hit) then
			take()
		end
	end)
end

-- Takes any own drop the character has walked near, even one inside a machine that a touch cannot reach.
local function reachDrops()
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return
	end
	for part, take in ownDrops do
		if (part.Position - root.Position).Magnitude <= Config.Bonus.drops.reach then
			take()
		end
	end
end

local function bindFinish(part: Instance)
	unbind(part)
	if not part:IsA("BasePart") then
		return
	end
	local own = Trove.new()
	bound[part] = own
	own:Connect(part.Touched, function(hit: BasePart)
		-- Asked on every finish, reward ready or not, so the server can stop the climb timer (ADR 0025).
		local now = os.clock()
		if now - lastFinishAsk >= ASK_GAP_SECONDS and touchedByMe(hit) then
			lastFinishAsk = now
			ClientNet.send(Remotes.RequestParkourReward, {})
		end
	end)
end

local function follow(tag: string, bind: (Instance) -> ())
	trove:Connect(CollectionService:GetInstanceAddedSignal(tag), bind)
	trove:Connect(CollectionService:GetInstanceRemovedSignal(tag), unbind)
	for _, part in CollectionService:GetTagged(tag) do
		bind(part)
	end
end

--[[
	Nothing to prepare; here so Main treats every controller the same way.
]]
function BonusController.init() end

--[[
	Binds every drop and the finish already streamed in, and each one that arrives later.
]]
function BonusController.start()
	Scheduler.every("DropReach", REACH_CHECKS_PER_SECOND, reachDrops)
	-- Coins stand still with reduced effects on (ADR 0033).
	trove:Connect(RunService.RenderStepped, function()
		local seconds = os.clock()
		local moving = not SettingsController.reducedEffects()
		for _, coin in coins do
			coin.step(seconds, moving)
		end
	end)
	follow(WorldKeys.Tags.CashDrop, bindDrop)
	follow(WorldKeys.Tags.ParkourFinish, bindFinish)
end

return BonusController
