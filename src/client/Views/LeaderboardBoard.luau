--!strict
-- LeaderboardBoard: the table drawn on both faces of the board in the middle of the map (ADR 0025, restyled in art pass
-- 2, ADR 0034): a title, a header row, one ranked row per player and a line for the server's record climb. It only draws; `LeaderboardController` says what
-- to show.
--
-- State owned: the SurfaceGuis it builds, in its Trove.
--
-- Usage:
--     local view = LeaderboardBoard.mount(boardPart, 6)
--     view.set("Top factories", { "Player", "Income", "Parkour" }, { { "Ada", "$12/s", "41.2s" } }, "No record yet")
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Theme = require(script.Parent.Parent.UI.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

export type View = {
	set: (title: string, header: { string }, rows: { { string } }, footer: string) -> (),
	destroy: () -> (),
}

-- Pixels per stud of the board, so text stays sharp at a distance.
local PIXELS_PER_STUD = 40
-- Column widths, as shares of the board: the rank, then the three columns `set` fills.
local RANK_WIDTH = 0.08
local COLUMNS = { 0.44, 0.24, 0.24 }
-- Each line's text fills this share of its band, so neighbouring lines never touch.
local TEXT_SHARE = 0.8
-- The table's margin inside the board, as a share of its size.
local MARGIN = 0.04
-- A thin rule under the title, as a share of a line's height.
local RULE_SHARE = 0.08

local LeaderboardBoard = {}

local function band(parent: Instance, top: number, height: number, color: Color3)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.Position = UDim2.fromScale(0, top)
	frame.Size = UDim2.fromScale(1, height)
	frame.Parent = parent
	return frame
end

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
	label.Position = UDim2.fromScale(x, top + height * (1 - TEXT_SHARE) / 2)
	label.Size = UDim2.fromScale(width, height * TEXT_SHARE)
	label.Font = if bold then Theme.fonts.heading else Theme.fonts.body
	label.TextColor3 = if bold then Theme.colors.text else Theme.colors.signText
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Theme.colors.textStroke
	label.Text = text
	label.Parent = parent
	return label
end

--[[
	Builds the table on both faces of a board part: a gold title over a rule, a dark header band, then one row per
	player on alternating stripes, each with its rank (the top three in medal colours), and the record line.
	@param part the board
	@param rowCount the most player rows it will show
	@return the view: `set` fills every line (missing rows are blank), `destroy` removes it
]]
function LeaderboardBoard.mount(part: BasePart, rowCount: number): View
	local look = Config.Art.board
	local medals: { Color3 } = {}
	for index, hex in look.rankColors do
		medals[index] = Color3.fromHex(hex)
	end
	local trove = Trove.new()
	local lines = rowCount + 3
	local height = 1 / lines
	type Face = {
		title: TextLabel,
		header: { TextLabel },
		rows: { { TextLabel } },
		ranks: { TextLabel },
		footer: TextLabel,
	}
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
		frame.Position = UDim2.fromScale(MARGIN, MARGIN)
		frame.Size = UDim2.fromScale(1 - 2 * MARGIN, 1 - 2 * MARGIN)
		frame.Parent = gui
		band(frame, height * (1 - RULE_SHARE), height * RULE_SHARE, Theme.colors.rim)
		band(frame, height, height, Color3.fromHex(look.headerColor))
		local stripe = Color3.fromHex(look.stripeColor)
		for row = 2, rowCount, 2 do
			band(frame, (row + 1) * height, height, stripe)
		end
		local face: Face = {
			title = cell(frame, "", 0, 1, 0, height * (1 - RULE_SHARE), true),
			header = {},
			rows = {},
			ranks = {},
			footer = cell(frame, "", 0, 1, (lines - 1) * height, height, false),
		}
		face.title.TextXAlignment = Enum.TextXAlignment.Center
		face.title.TextColor3 = Color3.fromHex(look.titleColor)
		face.footer.TextXAlignment = Enum.TextXAlignment.Center
		face.footer.TextColor3 = Theme.colors.mutedText
		local x = RANK_WIDTH
		for column, width in COLUMNS do
			face.header[column] = cell(frame, "", x, width, height, height, true)
			x += width
		end
		for row = 1, rowCount do
			local top = (row + 1) * height
			local rank = cell(frame, "", 0, RANK_WIDTH, top, height, true)
			rank.TextColor3 = medals[row] or Theme.colors.text
			face.ranks[row] = rank
			local cells: { TextLabel } = {}
			x = RANK_WIDTH
			for column, width in COLUMNS do
				cells[column] = cell(frame, "", x, width, top, height, false)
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
					face.ranks[row].Text = if values then tostring(row) else ""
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
