--!strict
-- BonusController: the things in the world the player can touch for a bonus (ADR 0024). Touching one of their own cash
-- drops asks the server to take it, and reaching the finish platform at the top of the parkour course asks for the
-- reward when it is ready. Other players' drops are hidden for this player. The server decides; this only asks.
--
-- Streaming-safe: drops and the finish are bound when they stream in and dropped when they leave.
--
-- State owned: one touch connection per bound part, and when the parkour reward was last asked for.
--
-- Usage, in Main:
--     BonusController.init()
--     BonusController.start()

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbuseCases = require(Shared:WaitForChild("Network"):WaitForChild("AbuseCases"))
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local WorldKeys = require(Shared:WaitForChild("Util"):WaitForChild("WorldKeys"))

local BonusController = {}

-- A touch fires many times while a character stands on a part; asking more than once a second is pointless.
local ASK_GAP_SECONDS = 1 -- const: how often one touch may ask again, not a tuning value

local trove = Trove.new()
local bound: { [Instance]: typeof(Trove.new()) } = {}
local lastFinishAsk = -math.huge

local function touchedByMe(hit: BasePart): boolean
	local character = Players.LocalPlayer.Character
	-- While the Studio abuse suite runs, the server counts every request it gets; a bonus request would spoil it.
	return character ~= nil
		and hit:IsDescendantOf(character)
		and Players.LocalPlayer:GetAttribute(AbuseCases.ATTRIBUTE) ~= true
end

local function unbind(part: Instance)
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
		return
	end
	local asked = false
	own:Connect(part.Touched, function(hit: BasePart)
		if not asked and touchedByMe(hit) then
			asked = true
			ClientNet.send(Remotes.RequestCollectDrop, { dropId = id })
		end
	end)
end

local function bindFinish(part: Instance)
	unbind(part)
	if not part:IsA("BasePart") then
		return
	end
	local own = Trove.new()
	bound[part] = own
	own:Connect(part.Touched, function(hit: BasePart)
		local parkour: ClientStore.Parkour? = ClientStore.get("parkour")
		local ready = parkour == nil or parkour.readyAt <= Workspace:GetServerTimeNow()
		local now = os.clock()
		if ready and now - lastFinishAsk >= ASK_GAP_SECONDS and touchedByMe(hit) then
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
	follow(WorldKeys.Tags.CashDrop, bindDrop)
	follow(WorldKeys.Tags.ParkourFinish, bindFinish)
end

return BonusController
