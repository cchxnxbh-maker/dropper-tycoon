--!strict
-- Assets: every sound, image or model ID the game uses, in one place (plan section 4.6). Phase 1 uses only sounds that
-- ship with every Roblox client (`rbxasset://`), so nothing has to be uploaded; real sounds replace them with the art
-- pass. Until then the reward sound is the purchase sound played higher.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local sound = Instance.new("Sound")
--     sound.SoundId = Config.Assets.Sounds.purchase

local Types = require("../Types/Config")

local Assets: Types.Assets = {
	Sounds = {
		-- A machine or level bought.
		purchase = "rbxasset://sounds/electronicpingshort.wav",
		-- A goal done, a daily reward or a new best time.
		reward = "rbxasset://sounds/electronicpingshort.wav",
	},
}

return Assets
