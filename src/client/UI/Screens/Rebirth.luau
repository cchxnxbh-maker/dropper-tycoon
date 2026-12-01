--!strict
-- Rebirth: the rebirth screen and its HUD button (ADR 0028). The button sits at the bottom, left of Boost, with a meter
-- that fills as the cycle earns towards a rebirth. It opens a panel in the middle of the screen: what a rebirth does,
-- how close it is, the Rebirth button, the player's points and rebirths, and the perk shop with one row per perk. It
-- only draws; `RebirthController` says what to show and what each press does.
--
-- State owned: the instances it builds, in its Trove.
--
-- Usage:
--     local view = Rebirth.mount(screenGui, 5)
--     view.setButton("Rebirth 40%", 0.4)
--     view.setStatus("Earn $2.5M ...", "Rebirth", false)
--     view.setPerks({ { id = "IncomeBoost", title = "Income Boost Lv 0/5", info = "+50% income", button = "10 pts",
--         enabled = true } })
--     view.onBuy(function(id) ... end)
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Widgets = require(script.Parent.Parent.Kit.Widgets)

-- One perk's row in the shop.
export type PerkRow = { id: string, title: string, info: string, button: string, enabled: boolean }

export type View = {
	-- The HUD button's text and how full its meter is, 0 to 1.
	setButton: (text: string, fill: number) -> (),
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	-- The line saying how close a rebirth is, and the Rebirth button's text and whether it can be pressed.
	setStatus: (status: string, confirm: string, enabled: boolean) -> (),
	setPoints: (points: string, rebirths: string) -> (),
	-- Up to the row count given to `mount`; extra rows hide.
	setPerks: (rows: { PerkRow }) -> (),
	onToggle: (listener: () -> ()) -> (),
	onConfirm: (listener: () -> ()) -> (),
	onBuy: (listener: (id: string) -> ()) -> (),
	destroy: () -> (),
}

-- How faint a button that cannot be pressed is drawn.
local DISABLED_TEXT = 0.5

local Rebirth = {}

local function enable(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.TextTransparency = if enabled then 0 else DISABLED_TEXT
end

local function centred(label: TextLabel): TextLabel
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

--[[
	Builds the HUD button and the hidden panel.
	@param parent the ScreenGui to build them in
	@param perkCount the most perk rows the shop shows
	@param strings `Config.Strings.Rebirth`, for the fixed text
	@return the view
]]
function Rebirth.mount(parent: Instance, perkCount: number, strings: { [string]: string }): View
	local trove = Trove.new()

	local button = trove:Add(Widgets.button({
		text = "",
		box = {
			size = UDim2.fromScale(0.14, 0.07),
			position = UDim2.fromScale(0.32, 0.97),
			anchor = Vector2.new(0.5, 1),
		},
	}))
	button.ClipsDescendants = true
	-- The meter fills the button from the left, behind its text.
	local meter = Instance.new("Frame")
	meter.BorderSizePixel = 0
	meter.BackgroundColor3 = Theme.colors.cash
	meter.BackgroundTransparency = 0.6
	meter.Size = UDim2.fromScale(0, 1)
	meter.ZIndex = 0
	meter.Parent = button
	button.Parent = parent

	-- Row heights, as shares of one unit: the fixed rows, then one per perk. Together they fill most of the panel,
	-- leaving room for the list's padding.
	local PERK_ROW = 1.8
	local fixedRows = 1.3 + 1.6 + 1.1 + 1.4 + 1.1 + 1.1 + 1.2
	local rowCount = fixedRows + perkCount * PERK_ROW
	local function row(share: number?): UDim2
		return UDim2.fromScale(1, (share or 1) * 0.84 / rowCount)
	end
	local panel = trove:Add(Widgets.panel({
		size = UDim2.fromScale(0.56, 0.9),
		position = UDim2.fromScale(0.5, 0.48),
		anchor = Vector2.new(0.5, 0.5),
	}))
	panel.Visible = false
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	centred(Widgets.label({ text = strings.title, heading = true, box = { size = row(1.3), order = nextOrder() } })).Parent =
		panel
	local explain = centred(Widgets.label({ text = strings.explain, box = { size = row(1.6), order = nextOrder() } }))
	explain.TextWrapped = true
	explain.Parent = panel
	local status = centred(Widgets.label({ text = "", heading = true, box = { size = row(1.1), order = nextOrder() } }))
	status.Parent = panel
	local confirm = Widgets.button({ text = "", box = { size = row(1.4), order = nextOrder() } })
	confirm.Parent = panel
	-- Points on the left and rebirths on the right share one row.
	local totals = Instance.new("Frame")
	totals.BackgroundTransparency = 1
	totals.Size = row(1.1)
	totals.LayoutOrder = nextOrder()
	local points = Widgets.label({ text = "", heading = true, box = { size = UDim2.fromScale(0.6, 1) } })
	points.TextColor3 = Theme.colors.cash
	points.Parent = totals
	local rebirths = Widgets.label({
		text = "",
		heading = true,
		box = { size = UDim2.fromScale(0.4, 1), position = UDim2.fromScale(0.6, 0) },
	})
	rebirths.TextXAlignment = Enum.TextXAlignment.Right
	rebirths.Parent = totals
	totals.Parent = panel
	centred(Widgets.label({ text = strings.shop, heading = true, box = { size = row(1.1), order = nextOrder() } })).Parent =
		panel

	type Slot = { frame: Frame, title: TextLabel, info: TextLabel, buy: TextButton, id: string }
	local slots: { Slot } = {}
	local buyListeners: { (id: string) -> () } = {}
	for _ = 1, perkCount do
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = row(PERK_ROW)
		frame.LayoutOrder = nextOrder()
		local title = Widgets.label({ text = "", heading = true, box = { size = UDim2.fromScale(0.7, 0.52) } })
		title.Parent = frame
		local info = Widgets.label({
			text = "",
			box = { size = UDim2.fromScale(0.7, 0.46), position = UDim2.fromScale(0, 0.54) },
		})
		info.Parent = frame
		local buy = Widgets.button({
			text = "",
			box = {
				size = UDim2.fromScale(0.28, 0.8),
				position = UDim2.fromScale(1, 0.5),
				anchor = Vector2.new(1, 0.5),
			},
		})
		buy.Parent = frame
		frame.Parent = panel
		local slot: Slot = { frame = frame, title = title, info = info, buy = buy, id = "" }
		trove:Connect(buy.Activated, function()
			if buy.Active and slot.id ~= "" then
				for _, listener in buyListeners do
					listener(slot.id)
				end
			end
		end)
		table.insert(slots, slot)
	end
	local close = Widgets.button({ text = strings.close, box = { size = row(1.2), order = nextOrder() } })
	close.Parent = panel
	panel.Parent = parent

	local view = {}

	function view.setButton(text: string, fill: number)
		if button.Text ~= text then
			button.Text = text
		end
		meter.Size = UDim2.fromScale(math.clamp(fill, 0, 1), 1)
	end

	function view.setOpen(open: boolean)
		panel.Visible = open
	end

	function view.isOpen(): boolean
		return panel.Visible
	end

	function view.setStatus(text: string, confirmText: string, enabled: boolean)
		status.Text = text
		confirm.Text = confirmText
		enable(confirm, enabled)
	end

	function view.setPoints(pointsText: string, rebirthsText: string)
		points.Text = pointsText
		rebirths.Text = rebirthsText
	end

	function view.setPerks(rows: { PerkRow })
		for index, slot in slots do
			local spec = rows[index]
			slot.frame.Visible = spec ~= nil
			if spec then
				slot.id = spec.id
				slot.title.Text = spec.title
				slot.info.Text = spec.info
				slot.buy.Text = spec.button
				enable(slot.buy, spec.enabled)
			end
		end
	end

	function view.onToggle(listener: () -> ())
		trove:Connect(button.Activated, listener)
		trove:Connect(close.Activated, listener)
	end

	function view.onConfirm(listener: () -> ())
		trove:Connect(confirm.Activated, function()
			if confirm.Active then
				listener()
			end
		end)
	end

	function view.onBuy(listener: (id: string) -> ())
		table.insert(buyListeners, listener)
	end

	function view.destroy()
		trove:Destroy()
	end

	return view
end

return Rebirth
