--!strict
-- HudController: shows the player's cash and income on the HUD (plan section 4.5), and a short message when a purchase
-- was refused for want of cash. Between server updates the counter is predicted: the last cash the server sent, plus
-- what the client's copy of the factory says has arrived since (`FactorySim.earnedBetween`). `Logic/CashDisplay`
-- eases small gaps and snaps big ones, so a server correction or a purchase shows at once. While a boost runs, the
-- prediction is multiplied by it, as the server pays.
--
-- It also runs the HUD's bonus parts (ADR 0024): the Boost button sends each click to the server and shows the meter,
-- the time the boost has left or its cooldown (ADR 0031), a line says when the parkour reward is ready (or, mid-climb,
-- the running timer), and a message shows each bonus paid, goal done, daily reward and climb time (ADR 0025), and each
-- rebirth and perk bought (ADR 0028).
--
-- State owned: the HUD's ScreenGui and view.
--
-- Usage, in Main:
--     HudController.init()
--     HudController.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CashDisplay = require(Shared:WaitForChild("Logic"):WaitForChild("CashDisplay"))
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local FactoryMirror = require(script.Parent.Parent.Net.FactoryMirror)
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))
local Hud = require(script.Parent.Parent.UI.Screens.Hud)
local NumberFormat = require(Shared:WaitForChild("Logic"):WaitForChild("NumberFormat"))
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

local HudController = {}

local BONUS_UPDATES_PER_SECOND = 4 -- const: how often the bonus labels refresh, not a tuning value

local trove = Trove.new()

--[[
	Nothing to prepare; here so Main treats every controller the same way.
]]
function HudController.init() end

--[[
	Builds the HUD and keeps it current.
]]
function HudController.start()
	local strings = Config.Strings.Hud
	local gui = trove:Add(Instance.new("ScreenGui"))
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local view = trove:Add(Hud.mount(gui), "destroy")
	view.setCash(Text.format(strings.cash, { cash = NumberFormat.cash(0) }))
	view.setRate(Text.format(strings.rate, { rate = NumberFormat.rate(0) }))
	local sync = Config.Tuning.Sync
	local counter = CashDisplay.new()
	-- The label changes at most `cashPerSecond` times a second (plan section 4.5).
	Scheduler.every("CashCounter", sync.cashPerSecond, function(dt: number)
		local last: ClientStore.Cash? = ClientStore.get("cash")
		if last == nil then
			return
		end
		local target = last.cash
		local sim = FactoryMirror.sim()
		local bonus: ClientStore.Bonus? = ClientStore.get("bonus")
		local boost = if bonus and Workspace:GetServerTimeNow() < bonus.boostUntil then bonus.boost else 1
		if sim then
			-- Predict from the exact step the server's cash counts up to. A step worked out from the time drifts from the
			-- server's, so items were counted twice and the counter jumped back at the next sync (ADR 0031).
			local from = if last.tick >= 0 then last.tick else FactoryMirror.tickAt(last.serverTime)
			local now = FactoryMirror.tickAt(Workspace:GetServerTimeNow())
			target += FactorySim.earnedBetween(sim, from, now) * boost
		end
		-- The rate shown includes a running boost, so it matches how fast the counter climbs (ADR 0031).
		local factory: ClientStore.Factory? = ClientStore.get("factory")
		local rate = if factory then factory.incomeRate else 0
		view.setRate(
			if boost > 1
				then Text.format(strings.rateBoosted, { rate = NumberFormat.rate(rate * boost), multiplier = boost })
				else Text.format(strings.rate, { rate = NumberFormat.rate(rate) })
		)
		local shown = CashDisplay.update(counter, target, dt, sync.cashEaseShare, sync.cashEaseSeconds)
		view.setCash(Text.format(strings.cash, { cash = NumberFormat.cash(shown) }))
	end)
	trove:Add(function()
		Scheduler.remove("CashCounter")
	end)
	trove:Add(ClientNet.on(Remotes.PurchaseRefused, function(payload: { buildableId: string, reason: string })
		if payload.reason == "notEnoughCash" then
			view.toast(Config.Strings.Purchase.notEnoughCash)
		end
	end))
	HudController.startBonuses(view)
end

-- Seconds to a tenth, like 41.2.
local function tenths(seconds: number): string
	return string.format("%.1f", math.max(0, seconds))
end

-- Minutes and seconds, like 12:34.
local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60) -- const: seconds in a minute
end

--[[
	Runs the Boost button, the parkour line and the bonus messages on a mounted HUD.
	@param view the HUD view
]]
function HudController.startBonuses(view: Hud.View)
	local strings = Config.Strings.Bonus
	local boost = Config.Bonus.boost
	view.onBoost(function()
		ClientNet.send(Remotes.RequestBoostClick, {})
	end)
	-- Countdowns change once a second; a few updates a second keep them on time.
	Scheduler.every("BonusHud", BONUS_UPDATES_PER_SECOND, function()
		local now = Workspace:GetServerTimeNow()
		local bonus: ClientStore.Bonus? = ClientStore.get("bonus")
		if bonus and now < bonus.boostUntil then
			view.setBoost(
				Text.format(
					strings.boostActive,
					{ multiplier = bonus.boost, seconds = math.ceil(bonus.boostUntil - now) }
				),
				(bonus.boostUntil - now) / boost.seconds
			)
		elseif bonus and now < bonus.readyAt then
			local cooldown = math.max(boost.cooldownSeconds, 1)
			view.setBoost(
				Text.format(strings.boostCooldown, { time = clock(bonus.readyAt - now) }),
				1 - (bonus.readyAt - now) / cooldown
			)
		else
			local clicks = if bonus then bonus.clicks else 0
			view.setBoost(
				Text.format(strings.boostButton, { clicks = clicks, needed = boost.clicks }),
				clicks / boost.clicks
			)
		end
		local parkour: ClientStore.Parkour? = ClientStore.get("parkour")
		local timer: ClientStore.ParkourTimer? = ClientStore.get("parkourTimer")
		if timer and timer.startedAt > 0 then
			view.setParkour(Text.format(strings.parkourTimer, { time = tenths(now - timer.startedAt) }))
		elseif parkour and parkour.readyAt > now then
			view.setParkour(Text.format(strings.parkourWait, { time = clock(parkour.readyAt - now) }))
		else
			view.setParkour(strings.parkourReady)
		end
	end)
	trove:Add(function()
		Scheduler.remove("BonusHud")
	end)
	trove:Add(ClientNet.on(Remotes.BonusPaid, function(payload: { kind: string, amount: number })
		if payload.kind == "boost" then
			view.toast(Text.format(strings.boostStarted, { multiplier = payload.amount }))
		else
			local template = if payload.kind == "drop" then strings.dropPaid else strings.parkourPaid
			view.toast(Text.format(template, { amount = NumberFormat.cash(payload.amount) }))
		end
	end))
	trove:Add(ClientNet.on(Remotes.ParkourFinished, function(payload: { name: string, time: number, record: boolean })
		local template = if payload.record then strings.parkourRecord else strings.parkourFinished
		view.toast(Text.format(template, { name = payload.name, time = tenths(payload.time) }))
	end))
	trove:Add(ClientNet.on(Remotes.ParkourClimbed, function(payload: { time: number, best: boolean })
		local template = if payload.best then strings.parkourBest else strings.parkourTime
		view.toast(Text.format(template, { time = tenths(payload.time) }))
	end))
	trove:Add(ClientNet.on(Remotes.GoalDone, function(payload: { id: string, amount: number })
		view.toast(Text.format(Config.Strings.Goals.done, { amount = NumberFormat.cash(payload.amount) }))
	end))
	local rebirth = Config.Strings.Rebirth
	trove:Add(ClientNet.on(Remotes.Reborn, function(payload: { points: number })
		view.toast(Text.format(rebirth.reborn, { points = payload.points }))
	end))
	trove:Add(ClientNet.on(Remotes.PerkBought, function(payload: { perkId: string, level: number })
		local key = string.lower(string.sub(payload.perkId, 1, 1)) .. string.sub(payload.perkId, 2)
		local name = Config.Strings.Perks[key] or payload.perkId
		view.toast(Text.format(rebirth.perkBought, { name = name, level = payload.level }))
	end))
	trove:Add(ClientNet.on(Remotes.PerkRefused, function(payload: { perkId: string, reason: string })
		if payload.reason == "notEnoughPoints" then
			view.toast(rebirth.notEnoughPoints)
		end
	end))
	trove:Add(ClientNet.on(Remotes.DailyPaid, function(payload: { day: number, amount: number })
		view.toast(
			Text.format(Config.Strings.Daily.paid, { day = payload.day, amount = NumberFormat.cash(payload.amount) })
		)
	end))
end

return HudController
