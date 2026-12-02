--!strict
-- OfflineService: pays what a factory earned while its owner was away (plan section 3.4, ADR 0009, ADR 0029).
--
-- The save keeps when the player was last seen playing (`offline.lastSeen`). It is stamped every
-- `Economy.offline.stampSeconds` while they play and once more as their session stops. When their save loads, the
-- service works out the away time and the pay with `Logic/Offline`, from the saved factory and their perks, then
-- stamps `lastSeen` and adds the cash in the same frame, without yielding. The stamp is saved first, so a crash can
-- lose a payout but never pay one twice. Pay arrives before the player can do anything, so there is never an unpaid
-- amount to settle before a rebirth (ADR 0010). The client is told with `OfflinePaid` and shows the welcome-back
-- screen.
--
-- A player is stamped only after their return was settled. If the settling save failed, it is tried again on the next
-- stamp, and a player who leaves before that keeps their old `lastSeen`, so the away time is not lost.
--
-- State owned: the `offline` section of every save (through DataService.mutate), and which players are settled.
--
-- Usage, in Main:
--     OfflineService.init()
--     OfflineService.start()
-- From DevService (the dev panel's test button):
--     OfflineService.test(player)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Offline = require(ReplicatedStorage.Shared.Logic.Offline)
local PrestigeService = require(script.Parent.PrestigeService)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Scheduler = require(ReplicatedStorage.Shared.Util.Scheduler)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Trove = require(ReplicatedStorage.Packages.Trove)

local TAG = "Offline"
local STEP_NAME = "OfflineStamp"

local OfflineService = {}

local trove = Trove.new()
local settled: { [Player]: boolean } = {}

-- Adds the payout to the player's cash and tells their client. Nothing happens for a payout of 0.
local function pay(player: Player, payout: Offline.Payout)
	if payout.amount <= 0 then
		return
	end
	EconomyService.add(player, payout.amount, "offline")
	ServerNet.send(player, Remotes.OfflinePaid, {
		amount = payout.amount,
		away = payout.away,
		paidSeconds = payout.paidSeconds,
		capSeconds = payout.capSeconds,
		share = payout.share,
	})
	Log.info(TAG, "offline earnings paid", { userId = player.UserId, amount = payout.amount, away = payout.away })
end

-- The payout for `away` seconds, from the player's saved factory and perks.
local function payoutFor(player: Player, away: number): Offline.Payout?
	local data = DataService.get(player)
	if data == nil then
		return nil
	end
	local effects = PrestigeService.effects(player)
	local rate = Offline.incomeRate(data.factory, effects, Config)
	return Offline.payout(away, rate, Config.Economy.offline, effects)
end

-- Works out the player's return, stamps them as seen now and pays. Runs once per session.
local function settle(player: Player)
	local data = DataService.get(player)
	if data == nil or settled[player] then
		return
	end
	local now = os.time()
	local payout = payoutFor(player, Offline.away(data.offline.lastSeen, now))
	local saved = DataService.mutate(player, "offlineSettle", function(save)
		save.offline.lastSeen = now
	end)
	if not saved or payout == nil then
		return
	end
	settled[player] = true
	pay(player, payout)
end

local function stamp(player: Player, reason: string)
	if not settled[player] then
		return
	end
	local now = os.time()
	DataService.mutate(player, reason, function(save)
		save.offline.lastSeen = now
	end)
end

local function stampAll()
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			if settled[player] then
				stamp(player, "offlineStamp")
			else
				settle(player)
			end
		end
	end
end

--[[
	Nothing to prepare; here so Main treats every service the same way.
]]
function OfflineService.init() end

--[[
	Settles each player's return when their save loads, and keeps `lastSeen` current while they play.
]]
function OfflineService.start()
	trove:Add(DataService.profileLoaded:Connect(settle))
	trove:Add(DataService.profileReleasing:Connect(function(player: Player)
		stamp(player, "offlineLeave")
	end))
	trove:Connect(Players.PlayerRemoving, function(player: Player)
		settled[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			settle(player)
		end
	end
	Scheduler.every(STEP_NAME, 1 / Config.Economy.offline.stampSeconds, stampAll)
	trove:Add(function()
		Scheduler.remove(STEP_NAME)
	end)
end

--[[
	Pays as if the player had been away `Economy.offline.devAwaySeconds`, without changing `lastSeen`, so the dev panel
	can show the welcome-back screen without leaving. For the dev command only.
	@param player who
	@return true when paid; false when their save is not loaded or their factory makes nothing
]]
function OfflineService.test(player: Player): boolean
	local payout = payoutFor(player, Config.Economy.offline.devAwaySeconds)
	if payout == nil or payout.amount <= 0 then
		return false
	end
	pay(player, payout)
	return true
end

return OfflineService
