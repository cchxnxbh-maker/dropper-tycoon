--!strict
-- GoalsController: keeps the goals list on screen (ADR 0025). It shows the first goals the player has not done, from
-- the done list the server sent, with progress worked out by the same `Logic/Goals` the server pays by. The server
-- decides when a goal is done; this only shows how close it is.
--
-- State owned: the goals ScreenGui and view.
--
-- Usage, in Main:
--     GoalsController.init()
--     GoalsController.start()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClientStore = require(script.Parent.Parent.Net.ClientStore)
local Config = require(Shared:WaitForChild("Config"))
local Goals = require(Shared:WaitForChild("Logic"):WaitForChild("Goals"))
local GoalsScreen = require(script.Parent.Parent.UI.Screens.Goals)
local NumberFormat = require(Shared:WaitForChild("Logic"):WaitForChild("NumberFormat"))
local Scheduler = require(Shared:WaitForChild("Util"):WaitForChild("Scheduler"))
local Text = require(Shared:WaitForChild("Util"):WaitForChild("Text"))
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Types = require(Shared:WaitForChild("Types"):WaitForChild("Config"))

local GoalsController = {}

local UPDATES_PER_SECOND = 2 -- const: how often progress refreshes, not a tuning value

local trove = Trove.new()

-- A goal's numbers as the player reads them: cash and income as money, counts as whole numbers.
local function formatted(goal: Types.Goal, amount: number): string
	if goal.kind == "income" or goal.kind == "cash" then
		return NumberFormat.cash(amount)
	end
	return tostring(math.floor(amount))
end

local function rows(): (string, { GoalsScreen.Row })
	local strings = Config.Strings.Goals
	local goals: ClientStore.Goals? = ClientStore.get("goals")
	local factory: ClientStore.Factory? = ClientStore.get("factory")
	local cash: ClientStore.Cash? = ClientStore.get("cash")
	local parkour: ClientStore.Parkour? = ClientStore.get("parkour")
	local done = if goals then goals.done else {}
	local stats = Goals.stats(
		if factory then factory.owned else {},
		if factory then factory.levels else {},
		if factory then factory.incomeRate else 0,
		if cash then cash.cash else 0,
		if parkour then parkour.best else 0
	)
	local list: { GoalsScreen.Row } = {}
	for _, goal in Goals.current(Config.Engagement.goals, done, Config.Engagement.shownGoals) do
		local value = Goals.value(goal, stats)
		table.insert(list, {
			text = Text.format(strings[goal.kind], { target = formatted(goal, goal.target) }),
			progress = Text.format(
				strings.progress,
				{ value = formatted(goal, value), target = formatted(goal, goal.target) }
			),
			fill = value / goal.target,
		})
	end
	return if #list == 0 then strings.allDone else strings.title, list
end

--[[
	Nothing to prepare; here so Main treats every controller the same way.
]]
function GoalsController.init() end

--[[
	Builds the list and keeps it current.
]]
function GoalsController.start()
	local gui = trove:Add(Instance.new("ScreenGui"))
	gui.Name = "Goals"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local view = trove:Add(GoalsScreen.mount(gui, Config.Engagement.shownGoals), "destroy")
	Scheduler.every("GoalsList", UPDATES_PER_SECOND, function()
		view.set(rows())
	end)
	trove:Add(function()
		Scheduler.remove("GoalsList")
	end)
end

return GoalsController
