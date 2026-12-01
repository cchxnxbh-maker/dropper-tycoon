--!strict
-- Hud: the always-on display (plan section 4.5): cash and cash per second at the top, a short message below them for
-- a moment when something needs saying, a line about the parkour reward, and the Boost button at the bottom with its
-- meter (ADR 0024). It only draws; `HudController` says what to show and what a click does.
--
-- State owned: the instances it builds, in its Trove.
--
-- Usage:
--     local view = Hud.mount(screenGui)
--     view.setCash("$1,234")
--     view.setRate("+$12/s")
--     view.toast("Not enough cash yet")
--     view.setBoost("Boost 3/20", 0.15)
--     view.setParkour("Parkour reward ready")
--     view.onBoost(function() ... end)
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Widgets = require(script.Parent.Parent.Kit.Widgets)

export type View = {
	setCash: (text: string) -> (),
	setRate: (text: string) -> (),
	toast: (text: string) -> (),
	-- The Boost button's text, and how full its meter is, 0 to 1.
	setBoost: (text: string, fill: number) -> (),
	setParkour: (text: string) -> (),
	-- Calls `listener` on every click of the Boost button.
	onBoost: (listener: () -> ()) -> (),
	destroy: () -> (),
}

-- How long a message stays, in seconds.
local TOAST_SECONDS = 2

local Hud = {}

--[[
	Builds the cash display.
	@param parent the ScreenGui to build it in
	@return the view: `setCash` and `setRate` change the two lines, `destroy` removes everything it built
]]
function Hud.mount(parent: Instance): View
	local trove = Trove.new()
	local panel = trove:Add(Widgets.panel({
		size = UDim2.fromScale(0.18, 0.1),
		position = UDim2.fromScale(0.5, 0.02),
		anchor = Vector2.new(0.5, 0),
	}))
	local cash = Widgets.label({ text = "", heading = true, box = { size = UDim2.fromScale(1, 0.55), order = 1 } })
	cash.TextXAlignment = Enum.TextXAlignment.Center
	cash.TextColor3 = Theme.colors.cash
	cash.Parent = panel
	local rate = Widgets.label({ text = "", box = { size = UDim2.fromScale(1, 0.3), order = 2 } })
	rate.TextXAlignment = Enum.TextXAlignment.Center
	rate.TextColor3 = Theme.colors.mutedText
	rate.Parent = panel
	panel.Parent = parent
	local message = trove:Add(Widgets.label({
		text = "",
		heading = true,
		box = {
			size = UDim2.fromScale(0.3, 0.04),
			position = UDim2.fromScale(0.5, 0.13),
			anchor = Vector2.new(0.5, 0),
		},
	}))
	message.TextXAlignment = Enum.TextXAlignment.Center
	message.TextColor3 = Theme.colors.text
	message.TextStrokeTransparency = 0.3
	message.Visible = false
	message.Parent = parent
	local parkour = trove:Add(Widgets.label({
		text = "",
		box = {
			size = UDim2.fromScale(0.3, 0.03),
			position = UDim2.fromScale(0.5, 0.17),
			anchor = Vector2.new(0.5, 0),
		},
	}))
	parkour.TextXAlignment = Enum.TextXAlignment.Center
	parkour.TextColor3 = Theme.colors.text
	parkour.TextStrokeTransparency = 0.3
	parkour.Parent = parent
	local boost = trove:Add(Widgets.button({
		text = "",
		box = {
			size = UDim2.fromScale(0.16, 0.07),
			position = UDim2.fromScale(0.5, 0.97),
			anchor = Vector2.new(0.5, 1),
		},
	}))
	boost.ClipsDescendants = true
	-- The meter fills the button from the left, behind its text.
	local meter = Instance.new("Frame")
	meter.BorderSizePixel = 0
	meter.BackgroundColor3 = Theme.colors.text
	meter.BackgroundTransparency = 0.75
	meter.Size = UDim2.fromScale(0, 1)
	meter.ZIndex = 0
	meter.Parent = boost
	boost.Parent = parent
	local shown = 0

	local view = {}

	function view.toast(text: string)
		shown += 1
		local mine = shown
		message.Text = text
		message.Visible = true
		task.delay(TOAST_SECONDS, function()
			-- Only the latest message hides itself, so a new one keeps its full time.
			if shown == mine then
				message.Visible = false
			end
		end)
	end

	function view.setCash(text: string)
		if cash.Text ~= text then
			cash.Text = text
		end
	end

	function view.setRate(text: string)
		if rate.Text ~= text then
			rate.Text = text
		end
	end

	function view.setBoost(text: string, fill: number)
		if boost.Text ~= text then
			boost.Text = text
		end
		meter.Size = UDim2.fromScale(math.clamp(fill, 0, 1), 1)
	end

	function view.setParkour(text: string)
		if parkour.Text ~= text then
			parkour.Text = text
		end
	end

	function view.onBoost(listener: () -> ())
		trove:Connect(boost.Activated, listener)
	end

	function view.destroy()
		trove:Destroy()
	end

	return view
end

return Hud
