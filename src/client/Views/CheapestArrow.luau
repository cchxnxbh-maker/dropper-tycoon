--!strict
-- CheapestArrow: the green arrow that floats over the cheapest pad the player can pay for now. It only draws;
-- `PadController` says which pad it points at, or none, and moves it up and down each frame.
--
-- State owned: the BillboardGui it builds, in its Trove.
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

-- Size in studs, and how high it floats: just above the pad's label, which reaches about 4.5 studs up.
local SIZE = UDim2.fromScale(3, 4)
local LIFT = 7.5
-- How far and how fast it moves up and down, so the eye catches it.
local BOB_STUDS = 0.6
local BOB_SPEED = 4
-- Seen from anywhere on the plot.
local MAX_DISTANCE = 250

local CheapestArrow = {}

--[[
	Builds the arrow, hidden until `show` gives it a pad.
	@param color the arrow's colour
	@param head the text drawn as the arrow's head
	@param parent where the gui lives; the player's PlayerGui
	@return the view: `show` points it at a pad or hides it, `bob` moves it for the time given, `destroy` removes it
]]
function CheapestArrow.mount(color: Color3, head: string, parent: Instance): View
	local trove = Trove.new()
	local gui = trove:Add(Instance.new("BillboardGui"))
	gui.Name = "CheapestArrow"
	gui.Size = SIZE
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
	shaft.Size = UDim2.fromScale(0.3, 0.5)
	local outline = Instance.new("UIStroke")
	outline.Thickness = 2
	outline.Transparency = 0.4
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
	tip.TextStrokeTransparency = 0.4
	tip.Parent = gui

	gui.Parent = parent

	return {
		show = function(pad: BasePart?)
			-- The Roblox types say Adornee is never nil, but nil is how a gui lets go of its part.
			gui.Adornee = pad :: any
			gui.Enabled = pad ~= nil
		end,
		bob = function(now: number)
			if gui.Enabled then
				gui.StudsOffsetWorldSpace = Vector3.new(0, LIFT + math.sin(now * BOB_SPEED) * BOB_STUDS, 0)
			end
		end,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return CheapestArrow
