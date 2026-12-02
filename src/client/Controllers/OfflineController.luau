--!strict
-- OfflineController: shows the welcome-back screen when the server says the factory earned while the player was away
-- (ADR 0029). The cash is already paid when the message arrives; the screen only tells the player, and its button
-- closes it. It listens from `init`, because the message is sent the moment the player's save loads.
--
-- State owned: the welcome-back ScreenGui and view, built on the first message.
--
-- Usage, in Main:
--     OfflineController.init()
--     OfflineController.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Config = require(Shared:WaitForChild("Config"))
local NumberFormat = require(Shared:WaitForChild("Logic"):WaitForChild("NumberFormat"))
local Offline = require(Shared:WaitForChild("Logic"):WaitForChild("Offline"))
local OfflineScreen = require(script.Parent.Parent.UI.Screens.Offline)
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

-- What `OfflinePaid` carries.
type Paid = { amount: number, away: number, paidSeconds: number, capSeconds: number, share: number }

local PERCENT = 100 -- const: a share to a percentage

local OfflineController = {}

local trove = Trove.new()
local view: OfflineScreen.View? = nil

-- A duration as the player reads it: "3h 12m", "2h" or "45m".
local function duration(seconds: number): string
	local strings = Config.Strings.Offline
	local hours, minutes = Offline.clock(seconds)
	if hours > 0 and minutes == 0 then
		return Text.format(strings.wholeHours, { hours = hours })
	elseif hours > 0 then
		return Text.format(strings.hours, { hours = hours, minutes = minutes })
	end
	return Text.format(strings.minutes, { minutes = minutes })
end

local function mounted(): OfflineScreen.View
	if view then
		return view
	end
	local gui = trove:Add(Instance.new("ScreenGui"))
	gui.Name = "Offline"
	gui.ResetOnSpawn = false
	-- Above the HUD and the other screens, since it is the first thing a returning player sees.
	gui.DisplayOrder = 10 -- const: draw order among the game's screens
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local built = trove:Add(OfflineScreen.mount(gui, Config.Strings.Offline :: { [string]: string }), "destroy")
	built.onClose(built.hide)
	view = built
	return built
end

local function onPaid(payload: Paid)
	local strings = Config.Strings.Offline
	mounted().show({
		amount = Text.format(strings.amount, { amount = NumberFormat.cash(payload.amount) }),
		away = Text.format(strings.away, { away = duration(payload.away) }),
		rules = Text.format(
			strings.rules,
			{ cap = duration(payload.capSeconds), rate = math.round(payload.share * PERCENT) }
		),
	})
end

--[[
	Starts listening, early, so the message sent as the save loads is not missed.
]]
function OfflineController.init()
	trove:Add(ClientNet.on(Remotes.OfflinePaid, onPaid))
end

--[[
	Nothing to start: the screen appears when the server says what was earned.
]]
function OfflineController.start() end

return OfflineController
