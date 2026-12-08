--!strict
-- PurchasePad: the floating sign over a purchase pad (task 12, restyled in art pass 2, ADR 0034): a small rounded panel
-- in the theme's colours, with what the pad sells and its price. The price is green while the player can pay it and
-- muted while they cannot. It only draws; `PadController` says what to show, and changes it when the pad starts
-- selling the next level.
--
-- State owned: the BillboardGui it builds, in its Trove.
--
-- Usage:
--     local view = PurchasePad.mount(padPart, "Coal Dropper", "$30")
--     view.set("Coal Dropper Lv 2", "$6")
--     view.setAffordable(false)
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Theme = require(script.Parent.Parent.UI.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

export type View = {
	set: (name: string, price: string) -> (),
	setAffordable: (affordable: boolean) -> (),
	destroy: () -> (),
}

-- The panel's corners, as a share of its height, and its inner margin, as a share of its size.
local CORNER = UDim.new(0.25, 0)
local MARGIN = 0.06
-- The name takes the top part of the panel, the price the rest.
local NAME_SHARE = 0.52

local PurchasePad = {}

local function line(text: string, top: number, height: number, color: Color3, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(MARGIN, top)
	label.Size = UDim2.fromScale(1 - 2 * MARGIN, height)
	label.Font = Theme.fonts.heading
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Theme.colors.textStroke
	label.Parent = parent
	return label
end

--[[
	Builds the sign over a pad.
	@param pad the pad part
	@param name what the pad sells: the machine's name, or its name and next level
	@param price the formatted price, or the word for free
	@return the view: `set` changes both lines, `setAffordable` colours the price, `destroy` removes the sign
]]
function PurchasePad.mount(pad: BasePart, name: string, price: string): View
	local look = Config.Art.pads
	local trove = Trove.new()
	local gui = trove:Add(Instance.new("BillboardGui"))
	gui.Size = UDim2.fromScale(look.labelWidth, look.labelHeight)
	gui.StudsOffsetWorldSpace = Vector3.new(0, look.labelLift, 0)
	gui.MaxDistance = look.labelDistance
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false

	local panel = Instance.new("Frame")
	panel.Size = UDim2.fromScale(1, 1)
	panel.BackgroundTransparency = Theme.transparency.panel
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = CORNER
	corner.Parent = panel
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = Theme.colors.rim
	rim.Thickness = Theme.rimThickness
	rim.Parent = panel
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(Theme.colors.panelTop, Theme.colors.panel)
	shade.Rotation = 90 -- const: degrees; top to bottom
	shade.Parent = panel
	-- The gradient tints a white background, so the panel's colours come from the gradient alone.
	panel.BackgroundColor3 = Color3.new(1, 1, 1)

	local nameLabel = line(name, MARGIN, NAME_SHARE - MARGIN, Theme.colors.text, panel)
	local priceLabel = line(price, NAME_SHARE, 1 - NAME_SHARE - MARGIN, Theme.colors.cash, panel)
	gui.Adornee = pad
	gui.Parent = pad

	return {
		set = function(newName: string, newPrice: string)
			nameLabel.Text = newName
			priceLabel.Text = newPrice
		end,
		setAffordable = function(affordable: boolean)
			priceLabel.TextColor3 = if affordable then Theme.colors.cash else Theme.colors.mutedText
		end,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return PurchasePad
