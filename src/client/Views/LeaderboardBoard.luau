--!strict
-- LeaderboardBoard: the table drawn on both faces of the board in the middle of the map (ADR 0025): a title, a header
-- row, one row per player and a line for the server's record climb. It only draws; `LeaderboardController` says what
-- to show.
--
-- State owned: the SurfaceGuis it builds, in its Trove.
--
-- Usage:
--     local view = LeaderboardBoard.mount(boardPart, 6)
--     view.set("Top factories", { "Player", "Income", "Parkour" }, { { "Ada", "$12/s", "41.2s" } }, "No record yet")
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent.Parent.UI.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

export type View = {
	set: (title: string, header: { string }, rows: { { string } }, footer: string) -> (),
	destroy: () -> (),
}

-- Pixels per stud of the board, so text stays sharp at a distance.
local PIXELS_PER_STUD = 40
-- Column widths, as shares of the board.
local COLUMNS = { 0.5, 0.25, 0.25 }

local LeaderboardBoard = {}

local function cell(
	parent: Instance,
	text: string,
	x: number,
	width: number,
	top: number,
	height: number,
	bold: boolean
)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(x, top)
	label.Size = UDim2.fromScale(width, height)
	label.Font = if bold then Theme.fonts.heading else Theme.fonts.body
	label.TextColor3 = if bold then Theme.colors.text else Theme.colors.signText
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.Parent = parent
	return label
end

--[[
	Builds the table on both faces of a board part.
	@param part the board
	@param rowCount the most player rows it will show
	@return the view: `set` fills every line (missing rows are blank), `destroy` removes it
]]
function LeaderboardBoard.mount(part: BasePart, rowCount: number): View
	local trove = Trove.new()
	local lines = rowCount + 3
	local height = 1 / lines
	type Face = { title: TextLabel, header: { TextLabel }, rows: { { TextLabel } }, footer: TextLabel }
	local faces: { Face } = {}
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = trove:Add(Instance.new("SurfaceGui"))
		gui.Face = side
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = PIXELS_PER_STUD
		gui.LightInfluence = 0
		gui.Adornee = part
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Position = UDim2.fromScale(0.04, 0.04)
		frame.Size = UDim2.fromScale(0.92, 0.92)
		frame.Parent = gui
		local face: Face = {
			title = cell(frame, "", 0, 1, 0, height, true),
			header = {},
			rows = {},
			footer = cell(frame, "", 0, 1, (lines - 1) * height, height * 0.8, false),
		}
		face.title.TextXAlignment = Enum.TextXAlignment.Center
		local x = 0
		for column, width in COLUMNS do
			face.header[column] = cell(frame, "", x, width, height, height * 0.8, true)
			x += width
		end
		for row = 1, rowCount do
			local cells: { TextLabel } = {}
			x = 0
			for column, width in COLUMNS do
				cells[column] = cell(frame, "", x, width, (row + 1) * height, height * 0.8, false)
				x += width
			end
			face.rows[row] = cells
		end
		gui.Parent = part
		table.insert(faces, face)
	end

	return {
		set = function(title: string, header: { string }, rows: { { string } }, footer: string)
			for _, face in faces do
				face.title.Text = title
				for column, label in face.header do
					label.Text = header[column] or ""
				end
				for row, cells in face.rows do
					local values = rows[row]
					for column, label in cells do
						label.Text = if values then values[column] or "" else ""
					end
				end
				face.footer.Text = footer
			end
		end,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return LeaderboardBoard
