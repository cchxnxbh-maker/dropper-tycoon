--!strict
-- Goals: the goals list on the right of the screen (ADR 0025): a heading, then one row per goal with its text, its
-- progress and a bar that fills as it gets closer. It only draws; `GoalsController` says what to show.
--
-- State owned: the instances it builds, in its Trove.
--
-- Usage:
--     local view = Goals.mount(screenGui, 3)
--     view.set("Goals", { { text = "Own 5 machines", progress = "3 / 5", fill = 0.6 } })
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))
local Widgets = require(script.Parent.Parent.Kit.Widgets)

export type Row = { text: string, progress: string, fill: number }
export type View = { set: (title: string, rows: { Row }) -> (), destroy: () -> () }

local ROW_HEIGHT = 0.24
local BAR_HEIGHT = 0.06

local Goals = {}

--[[
	Builds the list.
	@param parent the ScreenGui to build it in
	@param count the most rows it will show
	@return the view: `set` shows a heading and up to `count` rows (extra rows hide), `destroy` removes it
]]
function Goals.mount(parent: Instance, count: number): View
	local trove = Trove.new()
	local panel = trove:Add(Widgets.panel({
		size = UDim2.fromScale(0.2, 0.06 + 0.07 * count),
		-- On the right, clear of the dev panel on the left.
		position = UDim2.fromScale(0.99, 0.3),
		anchor = Vector2.new(1, 0),
	}))
	local heading = Widgets.label({ text = "", heading = true, box = { size = UDim2.fromScale(1, 0.16), order = 0 } })
	heading.Parent = panel
	type Slot = { frame: Frame, text: TextLabel, progress: TextLabel, bar: Frame }
	local slots: { Slot } = {}
	for index = 1, count do
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, ROW_HEIGHT)
		frame.LayoutOrder = index
		local text = Widgets.label({ text = "", heading = true, box = { size = UDim2.fromScale(0.7, 0.6) } })
		text.Parent = frame
		local progress = Widgets.label({
			text = "",
			box = { size = UDim2.fromScale(0.3, 0.6), position = UDim2.fromScale(0.7, 0) },
		})
		progress.TextXAlignment = Enum.TextXAlignment.Right
		progress.Parent = frame
		local track = Instance.new("Frame")
		track.BorderSizePixel = 0
		track.BackgroundColor3 = Theme.colors.mutedText
		track.BackgroundTransparency = 0.7
		track.Position = UDim2.fromScale(0, 1 - BAR_HEIGHT * 3)
		track.Size = UDim2.fromScale(1, BAR_HEIGHT * 3)
		track.Parent = frame
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Theme.colors.button
		bar.Size = UDim2.fromScale(0, 1)
		bar.Parent = track
		frame.Parent = panel
		table.insert(slots, { frame = frame, text = text, progress = progress, bar = bar })
	end
	panel.Parent = parent

	return {
		set = function(title: string, rows: { Row })
			heading.Text = title
			for index, slot in slots do
				local row = rows[index]
				slot.frame.Visible = row ~= nil
				if row then
					slot.text.Text = row.text
					slot.progress.Text = row.progress
					slot.bar.Size = UDim2.fromScale(math.clamp(row.fill, 0, 1), 1)
				end
			end
		end,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return Goals
