--!strict
-- BonusService: cash drops on each player's plot and the clicker boost (ADR 0024).
--
-- Cash drops: while a player has a plot, one gold coin (a drop) at a time appears on it at a random spot, a random
-- `Bonus.drops.minSeconds` to `maxSeconds` after the last one was taken or vanished. Touching it asks the server to
-- take it; the server checks the drop is theirs, still there and within reach, and pays `Logic/Bonus.worth` of their
-- factory's income. An untouched drop vanishes after `lifeSeconds`. The parts are a display; the drop list here is
-- the truth.
--
-- Boost: each click on the HUD's Boost button counts one on the player's meter. When it is full, EconomyService
-- multiplies their factory income for `Bonus.boost.seconds`, and the meter waits empty until the boost ends and then
-- for `cooldownSeconds` more (ADR 0031).
--
-- State owned: each player's current drop, the time of their next drop, and their boost meter. None is saved.
--
-- Usage, in Main:
--     BonusService.init()
--     BonusService.start()
-- From the handlers:
--     BonusService.collectDrop(player, payload.dropId)
--     BonusService.click(player)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Bonus = require(ReplicatedStorage.Shared.Logic.Bonus)
local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local FactoryService = require(script.Parent.FactoryService)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Pieces = require(ReplicatedStorage.Shared.Util.Pieces)
local PlotService = require(script.Parent.PlotService)
local PropArt = require(ReplicatedStorage.Shared.Logic.PropArt)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Rng = require(ReplicatedStorage.Shared.Logic.Rng)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)
local WorldKeys = require(ReplicatedStorage.Shared.Util.WorldKeys)

type Drop = { id: number, part: Part, expiresAt: number }
type Entry = { drop: Drop?, nextDropAt: number, clicks: number, readyAt: number }

local TAG = "Bonus"
local FOLDER_NAME = "CashDrops"
-- Drops are checked a few times a second; a drop's time is never this exact.
local CHECKS_PER_SECOND = 4 -- const: how often drop timers are looked at, not a tuning value

local BonusService = {}

local trove = Trove.new()
local entries: { [Player]: Entry } = {}
local folder: Folder
-- Taken in `init`, after Main has seeded the session.
local rng: Rng.Generator
local lastDropId = 0

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function sendState(player: Player, entry: Entry)
	local boost, boostUntil = EconomyService.getBoost(player)
	ServerNet.send(
		player,
		Remotes.BonusState,
		{ clicks = entry.clicks, boost = boost, boostUntil = boostUntil, readyAt = entry.readyAt }
	)
end

local function removeDrop(entry: Entry)
	local drop = entry.drop
	if drop then
		drop.part:Destroy()
		entry.drop = nil
	end
	entry.nextDropAt = now() + Bonus.dropDelay(rng:nextNumber(), Config.Bonus.drops)
end

local function spawnDrop(player: Player, entry: Entry)
	local drops = Config.Bonus.drops
	local x, z = Bonus.dropSpot(rng:nextNumber(), rng:nextNumber(), Config.Plots.baseSize, drops.inset)
	local ground = PlotService.toWorld(player, { x = x, z = z })
	if ground == nil then
		return
	end
	lastDropId += 1
	-- A gold coin from the theme (ADR 0034). Its owner's client spins it; parented last, so it arrives tagged.
	local spot = CFrame.new(ground + Vector3.new(0, drops.height, 0))
	local part = Pieces.make(PropArt.coin(Config.Art, drops), spot, nil)
	part:SetAttribute(WorldKeys.Attributes.DropId, lastDropId)
	part:SetAttribute(WorldKeys.Attributes.OwnerUserId, player.UserId)
	CollectionService:AddTag(part, WorldKeys.Tags.CashDrop)
	part.Parent = folder
	entry.drop = { id = lastDropId, part = part, expiresAt = now() + drops.lifeSeconds }
end

-- Spawns and expires drops for every player with a plot.
local function tick()
	local time = now()
	for player, entry in entries do
		local drop = entry.drop
		if drop and time >= drop.expiresAt then
			removeDrop(entry)
		elseif drop == nil and time >= entry.nextDropAt and PlotService.getPlot(player) then
			spawnDrop(player, entry)
		end
	end
end

local function join(player: Player)
	local entry = { drop = nil, nextDropAt = 0, clicks = 0, readyAt = 0 }
	entries[player] = entry
	entry.nextDropAt = now() + Bonus.dropDelay(rng:nextNumber(), Config.Bonus.drops)
	sendState(player, entry)
end

local function leave(player: Player)
	local entry = entries[player]
	if entry and entry.drop then
		entry.drop.part:Destroy()
	end
	entries[player] = nil
end

--[[
	Makes the folder the drop parts live in. Call once, before `start`.
]]
function BonusService.init()
	rng = Rng.stream("CashDrops")
	folder = trove:Add(Instance.new("Folder"))
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace
end

--[[
	Starts drops for each player once they have a plot, and forgets players who leave.
]]
function BonusService.start()
	Scheduler.every("CashDrops", CHECKS_PER_SECOND, tick)
	trove:Add(function()
		Scheduler.remove("CashDrops")
	end)
	trove:Add(PlotService.plotAssigned:Connect(join))
	trove:Connect(Players.PlayerRemoving, leave)
	for _, player in Players:GetPlayers() do
		if PlotService.getPlot(player) then
			join(player)
		end
	end
end

--[[
	Pays a cash drop the player touched, if it is theirs, still there and within reach.
	@param player who asked
	@param dropId the drop's number, from the request
	@return the amount paid; nil when the drop was not theirs, gone, or out of reach
]]
function BonusService.collectDrop(player: Player, dropId: number): number?
	local entry = entries[player]
	local drop = if entry then entry.drop else nil
	if entry == nil or drop == nil or drop.id ~= dropId then
		-- A drop taken a moment ago is often asked for twice by its touch; that is not cheating.
		return nil
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local offset = root.Position - drop.part.Position
	if offset.Magnitude > Config.Bonus.drops.reach + Config.Bonus.drops.size then
		Log.warn(TAG, "cash drop out of reach", { userId = player.UserId, distance = math.round(offset.Magnitude) })
		return nil
	end
	local amount = Bonus.worth(FactoryService.getIncomeRate(player), Config.Bonus.drops)
	removeDrop(entry)
	EconomyService.add(player, amount, "drop")
	ServerNet.send(player, Remotes.BonusPaid, { kind = "drop", amount = amount })
	return amount
end

--[[
	Counts one click on the player's boost meter, and starts the boost when the meter fills. Clicks while a boost runs
	or cools down are ignored.
	@param player who clicked
	@return true when this click started the boost
]]
function BonusService.click(player: Player): boolean
	local entry = entries[player]
	if entry == nil then
		return false
	end
	local _, boostUntil = EconomyService.getBoost(player)
	if boostUntil > 0 or now() < entry.readyAt then
		return false
	end
	local boost = Config.Bonus.boost
	local clicks, full = Bonus.click(entry.clicks, boost)
	entry.clicks = clicks
	if full then
		entry.readyAt = Bonus.boostReadyAt(now(), boost)
		EconomyService.setBoost(player, boost.multiplier, boost.seconds)
		ServerNet.send(player, Remotes.BonusPaid, { kind = "boost", amount = boost.multiplier })
	end
	sendState(player, entry)
	return full
end

return BonusService
