--!strict
-- CashCoin: the player's own cash drop drawn as a spinning, bobbing gold coin (art pass 2, ADR 0034). The server makes
-- the coin part from the theme (`PropArt.coin`); this view puts the symbol on both faces and moves the part on this
-- client only, so the server's copy, and every other player's view, never changes. It only draws;
-- `BonusController` says which coins are the player's and calls `step` every frame.
--
-- State owned: the symbols it builds, in its Trove, and the coin's resting frame.
--
-- Usage:
--     local view = CashCoin.mount(part)
--     view.step(os.clock(), true)
--     view.destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Theme = require(script.Parent.Parent.UI.Kit.Theme)
local Trove = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Trove"))

export type View = { step: (seconds: number, moving: boolean) -> (), destroy: () -> () }

-- A cylinder's flat faces are its own left and right, since its axis is its own x.
local FACES = { Enum.NormalId.Left, Enum.NormalId.Right }
-- Pixels per stud of the symbol, so it stays sharp up close.
local PIXELS_PER_STUD = 60

local CashCoin = {}

--[[
	Dresses a coin and remembers where it rests.
	@param part the coin part, as the server placed it
	@return the view: `step` spins and bobs the coin for the given clock time (or rests it when `moving` is false),
		`destroy` removes the symbols
]]
function CashCoin.mount(part: BasePart): View
	local look = Config.Art.coin
	local trove = Trove.new()
	local rest = part.CFrame
	local symbolColor = Color3.fromHex(look.symbolColor)
	for _, face in FACES do
		local gui = trove:Add(Instance.new("SurfaceGui"))
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = PIXELS_PER_STUD
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Theme.fonts.heading
		label.Text = Config.Strings.Bonus.coinSymbol
		label.TextScaled = true
		label.TextColor3 = symbolColor
		label.Parent = gui
		gui.Adornee = part
		gui.Parent = part
	end
	local spin = math.rad(look.spinDegreesPerSecond)
	local bobRate = 2 * math.pi / look.bobSeconds

	return {
		step = function(seconds: number, moving: boolean)
			if not moving then
				part.CFrame = rest
				return
			end
			local lift = look.bobStuds * math.sin(seconds * bobRate)
			part.CFrame = rest * CFrame.new(0, lift, 0) * CFrame.Angles(0, seconds * spin, 0)
		end,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return CashCoin
