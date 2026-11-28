--!strict
-- CashPop: one floating "+$" label that rises from a point and fades, then removes itself (ADR 0025). It only draws.
--
-- State owned: the part and label it builds, until they fade.
--
-- Usage:
--     CashPop.show(parentFolder, worldPosition, "+$120", Color3.new(1, 1, 0), 6, 1)

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.UI.Kit.Theme)

local SIZE = UDim2.fromScale(6, 2)

local CashPop = {}

--[[
	Shows one label rising and fading.
	@param parent where the anchor part lives while it shows
	@param position the world point it starts at
	@param text what it says
	@param color its colour
	@param rise how many studs it rises
	@param seconds how long it shows
]]
function CashPop.show(parent: Instance, position: Vector3, text: string, color: Color3, rise: number, seconds: number)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = position
	local gui = Instance.new("BillboardGui")
	gui.Size = SIZE
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.fonts.heading
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = anchor
	anchor.Parent = parent
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { Position = position + Vector3.new(0, rise, 0) }):Play()
	local fade = TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 })
	fade.Completed:Once(function()
		anchor:Destroy()
	end)
	fade:Play()
end

return CashPop
