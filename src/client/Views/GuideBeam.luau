--!strict
-- GuideBeam: a glowing line from the player's character to a part, so a new player can follow it to the next pad
-- (ADR 0030). It only draws; `TutorialController` says where it starts and ends, or hides it. Its look comes from
-- `Config.Art.guide` through the caller.
--
-- State owned: the Beam and its two Attachments, in its Trove.
--
-- Usage:
--     local beam = GuideBeam.mount({ color = Color3.fromHex("#3FD8FF"), width = 0.7, transparency = 0.2 })
--     beam.set(rootPart, padPart)
--     beam.set(nil, nil) -- hides it

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

export type Look = { color: Color3, width: number, transparency: number }
export type View = { set: (from: BasePart?, to: BasePart?) -> (), destroy: () -> () }

-- The line ends this far above the top of the part it points at, so it reads over the pad's glow.
local END_LIFT = 0.5

local GuideBeam = {}

--[[
	Builds the line, hidden until `set` gives it two parts.
	@param look its colour, width in studs and how see-through it is
	@return the view: `set` moves its ends or hides it, `destroy` removes it
]]
function GuideBeam.mount(look: Look): View
	local trove = Trove.new()
	local beam = trove:Add(Instance.new("Beam"))
	beam.Name = "TutorialGuide"
	beam.Color = ColorSequence.new(look.color)
	beam.Transparency = NumberSequence.new(look.transparency)
	beam.Width0 = look.width
	beam.Width1 = look.width
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Enabled = false
	-- A Beam draws only from inside Workspace; made by this client, it stays on this client.
	beam.Parent = Workspace

	-- Attachments die with their part, so each `set` makes new ones and drops the old.
	local ends = Trove.new()
	trove:Add(ends)

	return {
		set = function(from: BasePart?, to: BasePart?)
			ends:Clean()
			if from == nil or to == nil then
				beam.Enabled = false
				return
			end
			local start = ends:Add(Instance.new("Attachment"))
			start.Parent = from
			local finish = ends:Add(Instance.new("Attachment"))
			finish.Position = Vector3.new(0, to.Size.Y / 2 + END_LIFT, 0)
			finish.Parent = to
			beam.Attachment0 = start
			beam.Attachment1 = finish
			beam.Enabled = true
		end,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return GuideBeam
