--!strict
-- Theme: the colours, fonts and spacing every screen uses (ADR 0007). Changing the look of all UI is editing this file.
-- The look follows the foundry theme (ADR 0026, ADR 0027): dark iron panels with a warm gradient and a gold rim,
-- chunky rounded text with a dark outline, amber buttons, and cash in bright green.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     frame.BackgroundColor3 = Theme.colors.panel

local Theme = table.freeze({
	colors = table.freeze({
		panel = Color3.fromHex("#2A2422"),
		-- The top of a panel's gradient, warmer than its bottom.
		panelTop = Color3.fromHex("#4A3A30"),
		-- The rim round panels and buttons.
		rim = Color3.fromHex("#E8B023"),
		text = Color3.fromHex("#FFF8EC"),
		mutedText = Color3.fromHex("#D7C7B4"),
		-- The dark outline round all text, so it reads over any background.
		textStroke = Color3.fromHex("#1A1210"),
		cash = Color3.fromHex("#7CF06A"),
		button = Color3.fromHex("#F2A12E"),
		-- The bottom of a button's gradient.
		buttonBottom = Color3.fromHex("#D9761A"),
		buttonText = Color3.fromHex("#FFFFFF"),
		signText = Color3.fromHex("#FFFFFF"),
	}),
	fonts = table.freeze({
		body = Enum.Font.GothamBold,
		heading = Enum.Font.FredokaOne,
	}),
	transparency = table.freeze({
		panel = 0.08,
	}),
	cornerRadius = UDim.new(0, 12),
	padding = UDim.new(0, 10),
	-- Thickness of panel and button rims, and of the outline round text, in pixels.
	rimThickness = 3,
	textStrokeThickness = 2,
	-- Text never shrinks below or grows beyond these, in pixels, however big the screen.
	textSize = table.freeze({ min = 12, max = 32 }),
})

return Theme
