--!strict
-- CheapestArrow: the green arrow that floats over the cheapest pad the player can pay for now, with a glowing
-- outline on the pad itself. It only draws; `PadController` says which pad it points at, or none, and animates it
-- each frame: the arrow bobs and pulses in size, and the outline breathes.
--
-- State owned: the BillboardGui and the Highlight it builds, in its Trove.
--
-- Usage:
--     local arrow = CheapestArrow.mount(Color3.fromHex("#39E75F"), "▼", playerGui)
--     arrow.show(padPart)
--     arrow.bob(os.clock())
--     arrow.show(nil)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.UI.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

export type View = { show: (pad: BasePart?) -> (), bob: (now: number) -> (), destroy: () -> () }

-- Size in studs, and how high its centre floats: its bottom sits just above the pad's label, which reaches about
-- 4.5 studs up.
local WIDTH = 5
local HEIGHT = 7
local LIFT = 9
-- How far and how fast it moves up and down, and how much it swells, so the eye catches it.
local BOB_STUDS = 1.2
local BOB_SPEED = 5
local PULSE = 0.15
-- How see-through the pad's glow is at its faintest and its strongest.
local FILL_FAINT = 0.75
local FILL_STRONG = 0.35
-- Seen from anywhere on the plot.
local MAX_DISTANCE = 250

local CheapestArrow = {}

--[[
	Builds the arrow, hidden until `show` gives it a pad.
	@param color the arrow's colour
	@param head the text drawn as the arrow's head
	@param parent where the gui lives; the player's PlayerGui
	@return the view: `show` points the arrow and glow at a pad or hides both, `bob` moves it for the time given, `destroy` removes it
]]
function CheapestArrow.mount(color: Color3, head: string, parent: Instance): View
	local trove = Trove.new()
	local gui = trove:Add(Instance.new("BillboardGui"))
	gui.Name = "CheapestArrow"
	gui.Size = UDim2.fromScale(WIDTH, HEIGHT)
	gui.StudsOffsetWorldSpace = Vector3.new(0, LIFT, 0)
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local shaft = Instance.new("Frame")
	shaft.BackgroundColor3 = color
	shaft.BorderSizePixel = 0
	shaft.AnchorPoint = Vector2.new(0.5, 0)
	shaft.Position = UDim2.fromScale(0.5, 0)
	shaft.Size = UDim2.fromScale(0.34, 0.5)
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(1, 1, 1)
	outline.Thickness = 4
	outline.Transparency = 0
	outline.Parent = shaft
	shaft.Parent = gui

	local tip = Instance.new("TextLabel")
	tip.BackgroundTransparency = 1
	tip.Position = UDim2.fromScale(0, 0.4)
	tip.Size = UDim2.fromScale(1, 0.6)
	tip.Font = Theme.fonts.heading
	tip.Text = head
	tip.TextScaled = true
	tip.TextColor3 = color
	tip.TextStrokeColor3 = Color3.new(1, 1, 1)
	tip.TextStrokeTransparency = 0
	tip.Parent = gui

	gui.Parent = parent

	-- Seen through the belt and machines, so the pad stands out from anywhere on the plot.
	local glow = trove:Add(Instance.new("Highlight"))
	glow.Name = "CheapestPadGlow"
	glow.FillColor = color
	glow.OutlineColor = Color3.new(1, 1, 1)
	glow.FillTransparency = FILL_STRONG
	glow.OutlineTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Enabled = false
	-- A Highlight only draws from inside Workspace; made by this client, it stays on this client.
	glow.Parent = workspace

	return {
		show = function(pad: BasePart?)
			-- The Roblox types say Adornee is never nil, but nil is how a gui lets go of its part.
			gui.Adornee = pad :: any
			gui.Enabled = pad ~= nil
			glow.Adornee = pad :: any
			glow.Enabled = pad ~= nil
		end,
		bob = function(now: number)
			if gui.Enabled then
				local wave = math.sin(now * BOB_SPEED)
				local scale = 1 + PULSE * wave
				gui.StudsOffsetWorldSpace = Vector3.new(0, LIFT + wave * BOB_STUDS, 0)
				gui.Size = UDim2.fromScale(WIDTH * scale, HEIGHT * scale)
				glow.FillTransparency = FILL_FAINT + (FILL_STRONG - FILL_FAINT) * (wave + 1) / 2
			end
		end,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return CheapestArrow
