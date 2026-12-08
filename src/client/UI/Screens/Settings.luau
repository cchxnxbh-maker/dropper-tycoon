--!strict
-- Settings: the settings screen and its HUD button (ADR 0033). The button sits at the bottom, right of Boost, mirroring
-- Rebirth on the left. It opens a panel in the middle of the screen with a slider for each volume (drag or click the
-- bar, or press - and +), the menu size with < and >, the reduced effects switch, the build version and Close. It
-- only draws; `SettingsController` says what to show and what each press does.
--
-- State owned: the instances it builds and the slider being dragged, in its Trove.
--
-- Usage:
--     local view = Settings.mount(screenGui, { "master", "music" }, Config.Strings.Settings)
--     view.setVolume("music", 70, "70%")
--     view.onSlide(function(key, fraction) ... end)
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Widgets = require(script.Parent.Parent.Kit.Widgets)

export type View = {
	setOpen: (open: boolean) -> (),
	isOpen: () -> boolean,
	-- One slider's value, 0 to 100, and the text beside it.
	setVolume: (key: string, value: number, text: string) -> (),
	-- The menu size's text, and whether < and > can be pressed.
	setScale: (text: string, smaller: boolean, bigger: boolean) -> (),
	setReduced: (text: string) -> (),
	setVersion: (text: string) -> (),
	-- The HUD button and Close.
	onToggle: (listener: () -> ()) -> (),
	-- A slider pressed or dragged: how far along the bar, 0 to 1.
	onSlide: (listener: (key: string, fraction: number) -> ()) -> (),
	-- The slider being dragged was let go.
	onRelease: (listener: () -> ()) -> (),
	-- - or + beside a slider: -1 or 1.
	onStep: (listener: (key: string, direction: number) -> ()) -> (),
	-- < or > beside the menu size: -1 or 1.
	onScale: (listener: (direction: number) -> ()) -> (),
	onReduced: (listener: () -> ()) -> (),
	destroy: () -> (),
}

-- How faint a button that cannot be pressed is drawn.
local DISABLED_TEXT = 0.5
-- The slider's knob, as a share of the bar's height.
local KNOB = 1.6
-- The share of the panel's height the rows fill; the rest is margin and gaps.
local FILLED = 0.72
-- The margin above and below the rows, as a share of the panel's height, and the side margin as a multiple of it.
local EDGE = 0.03
local SIDE_EDGE = 1.5
-- How tall a row's buttons and labels are, as a share of the row, so rows have air between them.
local ITEM = 0.7

local SettingsScreen = {}

local function enable(button: TextButton, enabled: boolean)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.TextTransparency = if enabled then 0 else DISABLED_TEXT
end

local function centred(label: TextLabel): TextLabel
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

local function rowFrame(size: UDim2, order: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = size
	frame.LayoutOrder = order
	return frame
end

local function at(x: number, width: number, height: number?): Widgets.Box
	return {
		size = UDim2.fromScale(width, height or ITEM),
		position = UDim2.fromScale(x, 0.5),
		anchor = Vector2.new(0, 0.5),
	}
end

local function round(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function pointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

--[[
	Builds the HUD button and the hidden panel.
	@param parent the ScreenGui to build them in
	@param volumes the volume settings' keys, in the order the sliders are listed; each names its text in `strings`
	@param strings `Config.Strings.Settings`, for the fixed text
	@return the view
]]
function SettingsScreen.mount(parent: Instance, volumes: { string }, strings: { [string]: string }): View
	local trove = Trove.new()

	local open = trove:Add(Widgets.button({
		text = strings.button,
		box = {
			size = UDim2.fromScale(0.14, 0.07),
			position = UDim2.fromScale(0.68, 0.97),
			anchor = Vector2.new(0.5, 1),
		},
	}))
	open.Parent = parent

	-- Row heights, as shares of one unit: title, the sliders, size, effects and its line, version, Close. Together they
	-- fill `FILLED` of the panel; the rest is the even gap between rows, so nothing crowds its neighbour.
	local ROW = 1.3
	local rowCount = 1.5 + #volumes * ROW + ROW + ROW + 0.8 + 0.7 + 1.3
	local function row(share: number): UDim2
		return UDim2.fromScale(1, share * FILLED / rowCount)
	end
	local panel = trove:Add(Widgets.panel({
		size = UDim2.fromScale(0.72, 0.92),
		position = UDim2.fromScale(0.5, 0.5),
		anchor = Vector2.new(0.5, 0.5),
	}))
	-- More room round the edge and between rows than the kit's default.
	local padding = panel:FindFirstChildOfClass("UIPadding")
	if padding then
		padding.PaddingTop = UDim.new(EDGE, 0)
		padding.PaddingBottom = UDim.new(EDGE, 0)
		padding.PaddingLeft = UDim.new(EDGE * SIDE_EDGE, 0)
		padding.PaddingRight = UDim.new(EDGE * SIDE_EDGE, 0)
	end
	local list = panel:FindFirstChildOfClass("UIListLayout")
	if list then
		-- One gap between each pair of rows: the title, the sliders, five more rows.
		list.Padding = UDim.new((1 - FILLED - EDGE * 2) / (#volumes + 5), 0)
		-- Close is narrower than the panel; it sits in the middle.
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	panel.Visible = false
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	centred(Widgets.label({
		text = strings.title,
		heading = true,
		big = true,
		box = { size = row(1.5), order = nextOrder() },
	})).Parent =
		panel

	local slideListeners: { (key: string, fraction: number) -> () } = {}
	local releaseListeners: { () -> () } = {}
	local stepListeners: { (key: string, direction: number) -> () } = {}
	type Slider = { bar: GuiObject, fill: Frame, knob: Frame, value: TextLabel }
	local sliders: { [string]: Slider } = {}
	local dragging: string? = nil

	local function slide(key: string, x: number)
		local bar = sliders[key].bar
		local fraction = (x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1)
		for _, listener in slideListeners do
			listener(key, math.clamp(fraction, 0, 1))
		end
	end

	local function step(key: string, direction: number)
		for _, listener in stepListeners do
			listener(key, direction)
		end
	end

	for _, key in volumes do
		local frame = rowFrame(row(ROW), nextOrder())
		Widgets.label({ text = strings[key] or key, heading = true, big = true, box = at(0, 0.3) }).Parent = frame
		local down = Widgets.button({ text = strings.down, box = at(0.32, 0.08) })
		down.Parent = frame
		-- The bar is a button, so a press on it reaches this screen and not the camera behind it.
		local bar = Instance.new("TextButton")
		bar.Text = ""
		bar.AutoButtonColor = false
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Theme.colors.sliderTrack
		bar.Size = UDim2.fromScale(0.32, 0.26)
		bar.Position = UDim2.fromScale(0.44, 0.5)
		bar.AnchorPoint = Vector2.new(0, 0.5)
		round(bar)
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = Theme.colors.sliderFill
		fill.Size = UDim2.fromScale(1, 1)
		round(fill)
		fill.Parent = bar
		local knob = Instance.new("Frame")
		knob.BorderSizePixel = 0
		knob.BackgroundColor3 = Theme.colors.text
		knob.Size = UDim2.fromScale(KNOB, KNOB)
		knob.SizeConstraint = Enum.SizeConstraint.RelativeYY
		knob.AnchorPoint = Vector2.new(0.5, 0.5)
		knob.Position = UDim2.fromScale(1, 0.5)
		round(knob)
		local rim = Instance.new("UIStroke")
		rim.Color = Theme.colors.rim
		rim.Thickness = Theme.rimThickness
		rim.Parent = knob
		knob.Parent = bar
		bar.Parent = frame
		local up = Widgets.button({ text = strings.up, box = at(0.8, 0.08) })
		up.Parent = frame
		local value = Widgets.label({ text = "", heading = true, big = true, box = at(0.89, 0.11) })
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.Parent = frame
		frame.Parent = panel
		sliders[key] = { bar = bar, fill = fill, knob = knob, value = value }
		trove:Connect(bar.InputBegan, function(input: InputObject)
			if pointer(input) then
				dragging = key
				slide(key, input.Position.X)
			end
		end)
		trove:Connect(down.Activated, function()
			step(key, -1)
		end)
		trove:Connect(up.Activated, function()
			step(key, 1)
		end)
	end
	trove:Connect(UserInputService.InputChanged, function(input: InputObject)
		local key = dragging
		local moved = input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		if key and moved then
			slide(key, input.Position.X)
		end
	end)
	trove:Connect(UserInputService.InputEnded, function(input: InputObject)
		if dragging and pointer(input) then
			dragging = nil
			for _, listener in releaseListeners do
				listener()
			end
		end
	end)

	local scaleRow = rowFrame(row(ROW), nextOrder())
	Widgets.label({ text = strings.uiScale, heading = true, big = true, box = at(0, 0.4) }).Parent = scaleRow
	local smaller = Widgets.button({ text = strings.smaller, box = at(0.47, 0.12) })
	smaller.Parent = scaleRow
	local scaleValue = centred(Widgets.label({ text = "", heading = true, big = true, box = at(0.6, 0.25) }))
	scaleValue.Parent = scaleRow
	local bigger = Widgets.button({ text = strings.bigger, box = at(0.86, 0.12) })
	bigger.Parent = scaleRow
	scaleRow.Parent = panel

	local reducedRow = rowFrame(row(ROW), nextOrder())
	Widgets.label({ text = strings.reducedEffects, heading = true, big = true, box = at(0, 0.6) }).Parent = reducedRow
	local reduced = Widgets.button({ text = "", box = at(0.7, 0.28) })
	reduced.Parent = reducedRow
	reducedRow.Parent = panel
	Widgets.label({ text = strings.reducedEffectsInfo, box = { size = row(0.8), order = nextOrder() } }).Parent = panel
	local version = centred(Widgets.label({ text = "", box = { size = row(0.7), order = nextOrder() } }))
	version.Parent = panel
	local close = Widgets.button({
		text = strings.close,
		box = { size = UDim2.new(0.4, 0, row(1.3).Y.Scale, 0), order = nextOrder() },
	})
	close.Parent = panel
	panel.Parent = parent

	local view = {}

	function view.setOpen(isOpen: boolean)
		panel.Visible = isOpen
		if not isOpen and dragging then
			dragging = nil
			for _, listener in releaseListeners do
				listener()
			end
		end
	end

	function view.isOpen(): boolean
		return panel.Visible
	end

	function view.setVolume(key: string, value: number, text: string)
		local slider = sliders[key]
		if slider == nil then
			return
		end
		local share = math.clamp(value / 100, 0, 1) -- const: a percentage to a share
		slider.fill.Size = UDim2.fromScale(share, 1)
		slider.fill.Visible = share > 0
		slider.knob.Position = UDim2.fromScale(share, 0.5)
		slider.value.Text = text
	end

	function view.setScale(text: string, canSmaller: boolean, canBigger: boolean)
		scaleValue.Text = text
		enable(smaller, canSmaller)
		enable(bigger, canBigger)
	end

	function view.setReduced(text: string)
		reduced.Text = text
	end

	function view.setVersion(text: string)
		version.Text = text
	end

	function view.onToggle(listener: () -> ())
		trove:Connect(open.Activated, listener)
		trove:Connect(close.Activated, listener)
	end

	function view.onSlide(listener: (key: string, fraction: number) -> ())
		table.insert(slideListeners, listener)
	end

	function view.onRelease(listener: () -> ())
		table.insert(releaseListeners, listener)
	end

	function view.onStep(listener: (key: string, direction: number) -> ())
		table.insert(stepListeners, listener)
	end

	function view.onScale(listener: (direction: number) -> ())
		trove:Connect(smaller.Activated, function()
			if smaller.Active then
				listener(-1)
			end
		end)
		trove:Connect(bigger.Activated, function()
			if bigger.Active then
				listener(1)
			end
		end)
	end

	function view.onReduced(listener: () -> ())
		trove:Connect(reduced.Activated, listener)
	end

	function view.destroy()
		trove:Destroy()
	end

	return view
end

return SettingsScreen
