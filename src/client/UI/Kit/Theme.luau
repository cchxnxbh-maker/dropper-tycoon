--!strict
-- Theme: the colours, fonts and spacing every screen uses (ADR 0007), read from the active theme's `Config.Art.ui`
-- (ADR 0027). Changing the look of all UI is editing that config; this file only turns its plain data into Roblox
-- values.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     frame.BackgroundColor3 = Theme.colors.panel

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ui = Config.Art.ui
local hex = ui.colors

local Theme = table.freeze({
	colors = table.freeze({
		panel = Color3.fromHex(hex.panel),
		panelTop = Color3.fromHex(hex.panelTop),
		rim = Color3.fromHex(hex.rim),
		text = Color3.fromHex(hex.text),
		mutedText = Color3.fromHex(hex.mutedText),
		textStroke = Color3.fromHex(hex.textStroke),
		cash = Color3.fromHex(hex.cash),
		button = Color3.fromHex(hex.button),
		buttonBottom = Color3.fromHex(hex.buttonBottom),
		buttonText = Color3.fromHex(hex.buttonText),
		signText = Color3.fromHex(hex.signText),
		sliderTrack = Color3.fromHex(hex.sliderTrack),
		sliderFill = Color3.fromHex(hex.sliderFill),
	}),
	fonts = table.freeze({
		body = (Enum.Font :: any)[ui.fonts.body] :: Enum.Font,
		heading = (Enum.Font :: any)[ui.fonts.heading] :: Enum.Font,
	}),
	transparency = table.freeze({
		panel = ui.panelTransparency,
	}),
	cornerRadius = UDim.new(0, ui.cornerRadius),
	padding = UDim.new(0, ui.padding),
	-- Thickness of panel and button rims, and of the outline round text, in pixels.
	rimThickness = ui.rimThickness,
	textStrokeThickness = ui.textStrokeThickness,
	-- Text never shrinks below or grows beyond these, in pixels, however big the screen.
	-- `big` is the most headline text may grow to.
	textSize = table.freeze({ min = ui.textSizeMin, max = ui.textSizeMax, big = ui.textSizeBig }),
})

return Theme
