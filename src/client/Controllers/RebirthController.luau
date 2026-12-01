--!strict
-- RebirthController: runs the rebirth screen and the perk shop (ADR 0028). The HUD button shows how far this cycle is
-- towards a rebirth, then how many points one would pay, and opens the screen. The Rebirth button needs two presses a
-- moment apart, because a rebirth takes the factory away. Perk rows show each perk's level, what it does and its cost,
-- worked out by the same `Logic/Perks` and `Logic/Prestige` the server decides by. The server decides; this only asks.
--
-- State owned: the rebirth ScreenGui and view, and when the Rebirth button was armed.
--
-- Usage, in Main:
--     RebirthController.init()
--     RebirthController.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbuseCases = require(Shared:WaitForChild("Network"):WaitForChild("AbuseCases"))
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local NumberFormat = require(Shared:WaitForChild("Logic"):WaitForChild("NumberFormat"))
local Perks = require(Shared:WaitForChild("Logic"):WaitForChild("Perks"))
local Prestige = require(Shared:WaitForChild("Logic"):WaitForChild("Prestige"))
local RebirthScreen = require(script.Parent.Parent.UI.Screens.Rebirth)
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Types = require(Shared:WaitForChild("Types"):WaitForChild("Config"))

local RebirthController = {}

local UPDATES_PER_SECOND = 4 -- const: how often the screen refreshes, not a tuning value
local ARM_SECONDS = 4 -- const: how long the first press of Rebirth waits for the second, a feel value
local PERCENT = 100 -- const: a share to a percentage

local trove = Trove.new()
local armedAt = -math.huge

local function keyOf(id: string): string
	return string.lower(string.sub(id, 1, 1)) .. string.sub(id, 2)
end

local function perkName(id: string): string
	return Config.Strings.Perks[keyOf(id)] or id
end

-- What a rebirth now would pay, from the last cash and prestige the server sent.
local function gainNow(cash: ClientStore.Cash?, prestige: ClientStore.Prestige?): number
	local perks = if prestige then prestige.perks else {}
	local booster = Perks.effects(perks, Config.Perks).points
	return Prestige.gain(
		if cash then cash.lifetime else 0,
		if prestige then prestige.awarded else 0,
		booster,
		Config.Economy.rebirth
	)
end

-- What the perk's next level gives, or at the top level what it gives now.
local function infoOf(def: Types.PerkDef, levels: { [string]: number }): string
	local strings = Config.Strings.Rebirth
	local level = Perks.level(levels, def.id)
	local maxed = level >= #def.values
	local shown = Perks.shown(def, if maxed then level else level + 1, Config.Economy.offline)
	local value = if def.effect == "startCash" then NumberFormat.cash(shown) else shown
	local text = Text.format(Config.Strings.Perks[keyOf(def.id) .. "Info"] or "", { value = value })
	return Text.format(if maxed then strings.perkMaxed else strings.perkNext, { text = text })
end

local function perkRows(prestige: ClientStore.Prestige?): { RebirthScreen.PerkRow }
	local strings = Config.Strings.Rebirth
	local levels = if prestige then prestige.perks else {}
	local points = if prestige then prestige.points else 0
	local rows: { RebirthScreen.PerkRow } = {}
	for _, id in Perks.shopOrder(Config.Perks) do
		local def = Config.Perks[id]
		local offer = Perks.offer(id, levels, Config.Perks)
		local button: string
		local requires = def.requires
		if offer == nil then
			button = strings.perkMax
		elseif requires and not Perks.unlocked(def, levels) then
			button = Text.format(strings.perkNeeds, { name = perkName(requires.perk), level = requires.level })
		else
			button = Text.format(strings.perkBuy, { cost = offer.cost })
		end
		table.insert(rows, {
			id = id,
			title = Text.format(
				strings.perkLevel,
				{ name = perkName(id), level = Perks.level(levels, id), max = #def.values }
			),
			info = infoOf(def, levels),
			button = button,
			enabled = Perks.check(id, levels, points, Config.Perks) == nil,
		})
	end
	return rows
end

local function refresh(view: RebirthScreen.View)
	local strings = Config.Strings.Rebirth
	local rules = Config.Economy.rebirth
	local cash: ClientStore.Cash? = ClientStore.get("cash")
	local prestige: ClientStore.Prestige? = ClientStore.get("prestige")
	local earned = if cash then cash.earned else 0
	local ready = Prestige.unlocked(earned, rules)
	local gain = gainNow(cash, prestige)
	if ready then
		view.setButton(Text.format(strings.buttonReady, { points = gain }), 1)
	else
		local share = Prestige.progress(earned, rules)
		view.setButton(Text.format(strings.buttonLocked, { percent = math.floor(share * PERCENT) }), share)
	end
	if not view.isOpen() then
		return
	end
	local armed = os.clock() - armedAt < ARM_SECONDS
	if ready then
		view.setStatus(
			Text.format(strings.ready, { points = gain }),
			if armed then strings.confirmAgain else strings.confirm,
			true
		)
	else
		view.setStatus(
			Text.format(
				strings.locked,
				{ needed = NumberFormat.cash(rules.unlockCash), earned = NumberFormat.cash(earned) }
			),
			strings.confirm,
			false
		)
	end
	view.setPoints(
		Text.format(strings.points, { points = if prestige then prestige.points else 0 }),
		Text.format(strings.rebirths, { count = if prestige then prestige.rebirths else 0 })
	)
	view.setPerks(perkRows(prestige))
end

-- While the Studio abuse suite runs, the server counts every request it gets; a press would spoil the count.
local function suiteRunning(): boolean
	return Players.LocalPlayer:GetAttribute(AbuseCases.ATTRIBUTE) == true
end

--[[
	Nothing to prepare; here so Main treats every controller the same way.
]]
function RebirthController.init() end

--[[
	Builds the button and the screen and keeps them current.
]]
function RebirthController.start()
	local gui = trove:Add(Instance.new("ScreenGui"))
	gui.Name = "Rebirth"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local view = trove:Add(
		RebirthScreen.mount(gui, #Perks.sortedIds(Config.Perks), Config.Strings.Rebirth :: { [string]: string }),
		"destroy"
	)
	view.onToggle(function()
		view.setOpen(not view.isOpen())
		armedAt = -math.huge
		refresh(view)
	end)
	view.onConfirm(function()
		if suiteRunning() then
			return
		end
		if os.clock() - armedAt < ARM_SECONDS then
			armedAt = -math.huge
			ClientNet.send(Remotes.RequestRebirth, {})
			view.setOpen(false)
		else
			armedAt = os.clock()
		end
		refresh(view)
	end)
	view.onBuy(function(id: string)
		if not suiteRunning() then
			ClientNet.send(Remotes.RequestBuyPerk, { perkId = id })
		end
	end)
	Scheduler.every("RebirthScreen", UPDATES_PER_SECOND, function()
		refresh(view)
	end)
	trove:Add(function()
		Scheduler.remove("RebirthScreen")
	end)
	trove:Add(ClientStore.changed("prestige", function()
		refresh(view)
	end))
end

return RebirthController
