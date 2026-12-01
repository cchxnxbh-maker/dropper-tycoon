--!strict
-- Offline: the welcome-back screen (ADR 0029). A big panel in the middle of the screen: a title, the cash the factory
-- made while the player was away in large cash-coloured text, how long they were away, how the pay works, and one
-- button that closes it. It pops in with a short grow. It only draws; `OfflineController` says what to show.
--
-- State owned: the instances it builds, in its Trove.
--
-- Usage:
--     local view = Offline.mount(screenGui, Config.Strings.Offline)
--     view.show({ amount = "+$1.2M", away = "You were away 3h 12m", rules = "Pays up to 2h at 50%" })
--     view.onClose(function() view.hide() end)
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Widgets = require(script.Parent.Parent.Kit.Widgets)

-- The lines that change with each return.
export type Lines = { amount: string, away: string, rules: string }

export type View = {
	show: (lines: Lines) -> (),
	hide: () -> (),
	isOpen: () -> boolean,
	onClose: (listener: () -> ()) -> (),
	destroy: () -> (),
}

-- How the panel pops in: from this share of its size, over this many seconds. Feel values.
local POP_FROM = 0.6
local POP_SECONDS = 0.25

local Offline = {}

local function centred(label: TextLabel): TextLabel
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

--[[
	Builds the hidden panel.
	@param parent the ScreenGui to build it in
	@param strings `Config.Strings.Offline`, for the fixed text
	@return the view
]]
function Offline.mount(parent: Instance, strings: { [string]: string }): View
	local trove = Trove.new()

	-- Row heights, as shares of one unit; together they fill most of the panel, leaving room for the list's padding.
	local shares = { title = 1.5, earned = 0.9, amount = 2.1, away = 0.9, rules = 0.9, close = 1.4 }
	local total = shares.title + shares.earned + shares.amount + shares.away + shares.rules + shares.close
	local function row(share: number): UDim2
		return UDim2.fromScale(1, share * 0.84 / total)
	end

	local panel = trove:Add(Widgets.panel({
		size = UDim2.fromScale(0.5, 0.6),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	}))
	panel.Visible = false
	local list = panel:FindFirstChildOfClass("UIListLayout")
	if list then
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local pop = trove:Add(
		TweenService:Create(
			scale,
			TweenInfo.new(POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
	)

	centred(Widgets.label({
		text = strings.title,
		heading = true,
		big = true,
		box = { size = row(shares.title), order = 1 },
	})).Parent =
		panel
	centred(Widgets.label({ text = strings.earned, box = { size = row(shares.earned), order = 2 } })).Parent = panel
	local amount = centred(
		Widgets.label({ text = "", heading = true, big = true, box = { size = row(shares.amount), order = 3 } })
	)
	amount.TextColor3 = Theme.colors.cash
	amount.Parent = panel
	local away = centred(Widgets.label({ text = "", heading = true, box = { size = row(shares.away), order = 4 } }))
	away.Parent = panel
	local rules = centred(Widgets.label({ text = "", box = { size = row(shares.rules), order = 5 } }))
	rules.Parent = panel
	local close = Widgets.button({
		text = strings.close,
		box = { size = UDim2.fromScale(0.6, shares.close * 0.84 / total), order = 6 },
	})
	close.Parent = panel
	panel.Parent = parent

	local view = {}

	function view.show(lines: Lines)
		amount.Text = lines.amount
		away.Text = lines.away
		rules.Text = lines.rules
		panel.Visible = true
		scale.Scale = POP_FROM
		pop:Play()
	end

	function view.hide()
		panel.Visible = false
	end

	function view.isOpen(): boolean
		return panel.Visible
	end

	function view.onClose(listener: () -> ())
		trove:Connect(close.Activated, listener)
	end

	function view.destroy()
		trove:Destroy()
	end

	return view
end

return Offline
