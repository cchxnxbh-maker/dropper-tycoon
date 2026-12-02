--!strict
-- Tutorial: the new-player tutorial's card (ADR 0030). A wide panel at the bottom of the screen, above the Boost button:
-- a small "Step 2 of 5" line, the step's text in big letters, and a Skip button. It pops in each time the step
-- changes. At the end it shows one closing line without the step count or the button. It only draws;
-- `TutorialController` says what to show and what Skip does.
--
-- State owned: the instances it builds, in its Trove.
--
-- Usage:
--     local view = Tutorial.mount(screenGui, Config.Strings.Tutorial)
--     view.show("Step 1 of 5", "Walk onto the glowing pad to build a belt")
--     view.onSkip(function() ... end)
--     view.finish("You're a foundry boss! Keep building")
--     view.hide()
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Widgets = require(script.Parent.Parent.Kit.Widgets)

export type View = {
	show: (progress: string, text: string) -> (),
	finish: (text: string) -> (),
	hide: () -> (),
	onSkip: (listener: () -> ()) -> (),
	destroy: () -> (),
}

-- How the card pops in: from this share of its size, over this many seconds. Feel values, as on the welcome-back
-- screen.
local POP_FROM = 0.7
local POP_SECONDS = 0.25

local Tutorial = {}

local function centred(label: TextLabel): TextLabel
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

--[[
	Builds the hidden card.
	@param parent the ScreenGui to build it in
	@param strings `Config.Strings.Tutorial`, for the button's text
	@return the view
]]
function Tutorial.mount(parent: Instance, strings: { [string]: string }): View
	local trove = Trove.new()

	-- Bottom middle, just above the Boost button, so it never covers the cash at the top or the goals on the right.
	local panel = trove:Add(Widgets.panel({
		size = UDim2.fromScale(0.5, 0.18),
		position = UDim2.fromScale(0.5, 0.88),
		anchor = Vector2.new(0.5, 1),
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

	local progress = centred(Widgets.label({ text = "", box = { size = UDim2.fromScale(1, 0.18), order = 1 } }))
	progress.Parent = panel
	local line = centred(
		Widgets.label({ text = "", heading = true, big = true, box = { size = UDim2.fromScale(1, 0.42), order = 2 } })
	)
	line.TextColor3 = Theme.colors.text
	line.Parent = panel
	local skip = Widgets.button({ text = strings.skip, box = { size = UDim2.fromScale(0.22, 0.2), order = 3 } })
	skip.Parent = panel
	panel.Parent = parent

	local function popIn()
		panel.Visible = true
		scale.Scale = POP_FROM
		pop:Play()
	end

	local view = {}

	function view.show(progressText: string, text: string)
		if panel.Visible and line.Text == text then
			return
		end
		progress.Text = progressText
		progress.Visible = true
		line.Text = text
		skip.Visible = true
		popIn()
	end

	function view.finish(text: string)
		progress.Visible = false
		skip.Visible = false
		line.Text = text
		line.TextColor3 = Theme.colors.cash
		popIn()
	end

	function view.hide()
		panel.Visible = false
		line.TextColor3 = Theme.colors.text
	end

	function view.onSkip(listener: () -> ())
		trove:Connect(skip.Activated, listener)
	end

	function view.destroy()
		trove:Destroy()
	end

	return view
end

return Tutorial
