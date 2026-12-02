--!strict
-- TutorialController: shows the new-player tutorial (ADR 0030). While the server says the tutorial is running, a card
-- at the bottom of the screen shows the step's line, a glowing line runs from the character to the step's pad, and a
-- bobbing arrow floats over that pad (the cheapest-pad arrow stays hidden meanwhile, see PadController). Skip asks the
-- server to end it. When the last step is finished the card shows a closing line for a few seconds. The server decides
-- every step; this only shows them.
--
-- Streaming-safe: the pad is looked up a few times a second among the pads that are streamed in, so the guide appears
-- once the pad arrives and follows a respawned character.
--
-- State owned: the tutorial ScreenGui, card, guide line and arrow, and whether this player pressed Skip.
--
-- Usage, in Main:
--     TutorialController.init()
--     TutorialController.start()

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbuseCases = require(Shared:WaitForChild("Network"):WaitForChild("AbuseCases"))
local CheapestArrow = require(script.Parent.Parent.Views.CheapestArrow)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local GuideBeam = require(script.Parent.Parent.Views.GuideBeam)
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Tutorial = require(Shared:WaitForChild("Logic"):WaitForChild("Tutorial"))
local TutorialScreen = require(script.Parent.Parent.UI.Screens.Tutorial)
local WorldKeys = require(Shared:WaitForChild("Util"):WaitForChild("WorldKeys"))

-- The guide is pointed again this often, to catch pads streaming in and a respawned character.
local GUIDE_CHECKS_PER_SECOND = 4 -- const: how often the guide is refreshed, not a tuning value

local TutorialController = {}

local trove = Trove.new()
local card: TutorialScreen.View? = nil
local beam: GuideBeam.View? = nil
local arrow: CheapestArrow.View? = nil
-- The machine whose pad the guide points at; nil when the tutorial is not running.
local targetId: string? = nil
-- What the guide was last pointed at, so it is only rebuilt on a change.
local pointedFrom: BasePart? = nil
local pointedTo: BasePart? = nil
-- Whether the tutorial was running when the last state arrived, and whether this player pressed Skip.
local running = false
local skipped = false
-- Counts closing cards, so only the latest one hides itself.
local finishes = 0

local function rootPart(): BasePart?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- The player's own pad that sells `id`, if it is streamed in.
local function padFor(id: string): BasePart?
	for _, pad in CollectionService:GetTagged(WorldKeys.Tags.PurchasePad) do
		local folder = pad.Parent
		local plot = if folder then folder.Parent else nil
		if
			pad:IsA("BasePart")
			and pad:GetAttribute(WorldKeys.Attributes.BuildableId) == id
			and plot
			and plot:GetAttribute(WorldKeys.Attributes.OwnerUserId) == Players.LocalPlayer.UserId
		then
			return pad
		end
	end
	return nil
end

local function point()
	local root = if targetId then rootPart() else nil
	local pad = if targetId then padFor(targetId) else nil
	if root == pointedFrom and pad == pointedTo then
		return
	end
	pointedFrom = root
	pointedTo = pad
	if beam then
		beam.set(root, pad)
	end
	if arrow then
		arrow.show(pad)
	end
end

local function finish(view: TutorialScreen.View)
	finishes += 1
	local mine = finishes
	view.finish(Config.Strings.Tutorial.finished)
	task.delay(Config.Engagement.tutorial.finishSeconds, function()
		if finishes == mine then
			view.hide()
		end
	end)
end

local function onState(state: ClientStore.Tutorial)
	local view = card
	if view == nil then
		return
	end
	local steps = Config.Engagement.tutorial.steps
	local step = steps[state.step]
	if state.done or step == nil then
		targetId = nil
		-- Only a player who just finished the last step sees the closing line; a returning player sees nothing.
		if running and not skipped then
			finish(view)
		else
			view.hide()
		end
		running = false
	else
		running = true
		skipped = false
		targetId = step.buildable
		local strings = Config.Strings.Tutorial
		view.show(
			Text.format(strings.progress, { index = state.step, count = #steps }),
			strings[Tutorial.textKey(step.id)]
		)
	end
	point()
end

local function onSkip()
	-- While the Studio abuse suite runs, the server counts every request it gets; a press would spoil the count.
	if Players.LocalPlayer:GetAttribute(AbuseCases.ATTRIBUTE) == true then
		return
	end
	skipped = true
	targetId = nil
	if card then
		card.hide()
	end
	point()
	ClientNet.send(Remotes.RequestSkipTutorial, {})
end

--[[
	Nothing to prepare; the state arrives in ClientStore, which keeps it until `start` reads it.
]]
function TutorialController.init() end

--[[
	Builds the card, the guide line and the arrow, and follows the tutorial state from the server.
]]
function TutorialController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = trove:Add(Instance.new("ScreenGui"))
	gui.Name = "Tutorial"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui
	local view = trove:Add(TutorialScreen.mount(gui, Config.Strings.Tutorial :: { [string]: string }), "destroy")
	view.onSkip(onSkip)
	card = view

	local guide = Config.Art.guide
	local color = Color3.fromHex(guide.color)
	beam = trove:Add(
		GuideBeam.mount({ color = color, width = guide.beamWidth, transparency = guide.beamTransparency }),
		"destroy"
	)
	local shown = trove:Add(CheapestArrow.mount(color, Config.Strings.Purchase.arrow, playerGui), "destroy")
	arrow = shown

	Scheduler.every("TutorialGuide", GUIDE_CHECKS_PER_SECOND, point)
	Scheduler.onRender("TutorialArrow", function()
		shown.bob(os.clock())
	end)
	trove:Add(ClientStore.changed("tutorial", onState))
end

return TutorialController
