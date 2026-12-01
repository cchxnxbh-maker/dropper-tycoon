--!strict
-- PrestigeService: rebirth, prestige points and perks (plan section 3.4, ADR 0010, ADR 0028).
--
-- A rebirth is allowed once the current cycle has earned `Economy.rebirth.unlockCash` (counted by EconomyService). It
-- pays the points `Logic/Prestige` works out from lifetime earnings, starts a new cash cycle with the Head Start perk's
-- cash, and fires `reborn`, on which PurchaseService takes every machine away. All of that happens in one frame,
-- without yielding, so a save can never hold half a rebirth.
--
-- Perks are bought with points in the perk shop, one level at a time, by the rules in `Logic/Perks`. Other services
-- read what owned perks do through `effects`: FactoryService runs the sim with the income and dropper speed, and
-- PurchaseService and the pads price with the discount. `perksChanged` fires after every purchase.
--
-- State owned: the `prestige` section of every save (through DataService.mutate).
--
-- Usage, in Main:
--     PrestigeService.init()
--     PrestigeService.start()
-- From a later service:
--     local effects = PrestigeService.effects(player)
--     PrestigeService.reborn:Connect(function(player) ... end)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local Log = require(ReplicatedStorage.Shared.Util.Log)
local Perks = require(ReplicatedStorage.Shared.Logic.Perks)
local Prestige = require(ReplicatedStorage.Shared.Logic.Prestige)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local ServerNet = require(script.Parent.Parent.Net.ServerNet)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)

-- Spelled out here because Wally's package link files do not re-export the Signal package's types.
export type PlayerSignal = {
	Connect: (self: any, listener: (player: Player) -> ()) -> { Disconnect: (self: any) -> () },
	Fire: (self: any, player: Player) -> (),
}

-- Why a rebirth was refused: not allowed yet, or the save is not loaded or could not take the change.
export type RebirthRefusal = "locked" | "failed"

local TAG = "Prestige"

local PrestigeService = {}

--[[
	Fires after a rebirth, once points are paid and cash is reset. Carries the player. PurchaseService clears the
	factory on it.
]]
PrestigeService.reborn = (Signal.new() :: any) :: PlayerSignal

--[[
	Fires after a perk level is bought, or the perks are reset. Carries the player. FactoryService rebuilds the sim on it.
]]
PrestigeService.perksChanged = (Signal.new() :: any) :: PlayerSignal

local trove = Trove.new()

-- Saved perk levels of perks this build knows.
local function levelsOf(player: Player): { [string]: number }
	local data = DataService.get(player)
	local levels: { [string]: number } = {}
	if data then
		for id, level in data.prestige.perks do
			if Config.Perks[id] then
				levels[id] = level
			end
		end
	end
	return levels
end

local function sendState(player: Player)
	local data = DataService.get(player)
	if data then
		ServerNet.send(player, Remotes.PrestigeState, {
			points = data.prestige.points,
			awarded = data.prestige.awarded,
			rebirths = data.prestige.rebirths,
			perks = data.prestige.perks,
		})
	end
end

--[[
	Nothing to prepare; here so Main treats every service the same way.
]]
function PrestigeService.init() end

--[[
	Sends each player their prestige once their save loads.
]]
function PrestigeService.start()
	trove:Add(DataService.profileLoaded:Connect(sendState))
	for _, player in Players:GetPlayers() do
		if DataService.isPlaying(player) then
			sendState(player)
		end
	end
end

--[[
	What the player's perks add up to.
	@param player who
	@return the effects; no-perk effects (multipliers 1, start cash 0) while the save is not loaded
]]
function PrestigeService.effects(player: Player): Perks.Effects
	return Perks.effects(levelsOf(player), Config.Perks)
end

--[[
	Rebirths the player if the current cycle has earned enough: pays the points, starts a new cash cycle and fires
	`reborn`.
	@param player who asked
	@return nil when done; otherwise why not
]]
function PrestigeService.tryRebirth(player: Player): RebirthRefusal?
	local data = DataService.get(player)
	local rules = Config.Economy.rebirth
	if data == nil then
		return "failed"
	end
	if not Prestige.unlocked(EconomyService.getEarned(player), rules) then
		return "locked"
	end
	local effects = PrestigeService.effects(player)
	local lifetime = EconomyService.getLifetime(player)
	local gain = Prestige.gain(lifetime, data.prestige.awarded, effects.points, rules)
	local total = math.max(data.prestige.awarded, Prestige.totalPoints(lifetime, rules))
	local saved = DataService.mutate(player, "rebirth", function(save)
		save.prestige.points += gain
		save.prestige.awarded = total
		save.prestige.rebirths += 1
	end)
	if not saved then
		return "failed"
	end
	if not EconomyService.startCycle(player, effects.startCash) then
		-- The points are paid but the cash could not reset; the player keeps both rather than losing either.
		Log.error(TAG, "rebirth paid but cash not reset", { userId = player.UserId })
	end
	PrestigeService.reborn:Fire(player)
	ServerNet.send(player, Remotes.Reborn, { points = gain })
	sendState(player)
	Log.info(TAG, "rebirth", { userId = player.UserId, gain = gain, lifetime = lifetime })
	return nil
end

--[[
	Buys the perk's next level if every rule allows it. A refusal is sent to the client.
	@param player who asked
	@param id the perk's ID, from the request
	@return nil when bought; otherwise the reason it was not (`Perks.Reason`, or "failed" when the save could not take
	the change)
]]
function PrestigeService.tryBuyPerk(player: Player, id: string): string?
	local data = DataService.get(player)
	if data == nil then
		return "failed"
	end
	local levels = levelsOf(player)
	local reason = Perks.check(id, levels, data.prestige.points, Config.Perks)
	if reason then
		ServerNet.send(player, Remotes.PerkRefused, { perkId = id, reason = reason })
		return reason
	end
	local offer = Perks.offer(id, levels, Config.Perks) :: Perks.Offer
	local saved = DataService.mutate(player, "perk", function(save)
		save.prestige.points -= offer.cost
		save.prestige.perks[id] = offer.level
	end)
	if not saved then
		return "failed"
	end
	PrestigeService.perksChanged:Fire(player)
	ServerNet.send(player, Remotes.PerkBought, { perkId = id, level = offer.level })
	sendState(player)
	Log.debug(TAG, "perk bought", { userId = player.UserId, id = id, level = offer.level })
	return nil
end

--[[
	Forgets every point, perk and rebirth, for the dev panel's Reset prestige. Cash and machines stay.
	@param player who
	@return true when saved
]]
function PrestigeService.reset(player: Player): boolean
	local saved = DataService.mutate(player, "devResetPrestige", function(save)
		save.prestige = { points = 0, awarded = 0, rebirths = 0, perks = {} }
	end)
	if saved then
		PrestigeService.perksChanged:Fire(player)
		sendState(player)
	end
	return saved
end

return PrestigeService
