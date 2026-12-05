--!strict
-- Audio: how the game sounds (plan section 4.6, ADR 0032). Each sound is a row played by name, such as
-- `SoundController.play("Purchase")`. A row names its asset in `Config/Assets.luau`, the group whose volume it follows,
-- and the caps that stop a hundred droppers from playing a hundred sounds. Adding a sound is a row here, an ID in
-- Assets, and one call where it happens.
--
-- Volumes are 0 to 1. A sound is heard at its own volume times its group's times `master`. Each player's settings
-- (ADR 0033) scale the groups and the master for them.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local row = Config.Audio.sounds.OreDrop

local Types = require("../Types/Config")

local Audio: Types.Audio = {
	master = 1,
	groups = {
		Music = 0.3,
		SFX = 0.8,
		UI = 0.6,
	},
	sounds = {
		Purchase = { asset = "purchase", group = "SFX", volume = 0.7, speed = 1, jitter = 0, gap = 0.1, playing = 2 },
		Perk = { asset = "perk", group = "SFX", volume = 0.7, speed = 1, jitter = 0, gap = 0.1, playing = 2 },
		Reward = { asset = "reward", group = "SFX", volume = 0.8, speed = 1, jitter = 0, gap = 0.3, playing = 1 },
		Goal = { asset = "goal", group = "SFX", volume = 0.7, speed = 1, jitter = 0, gap = 0.5, playing = 1 },
		Rebirth = { asset = "rebirth", group = "SFX", volume = 0.9, speed = 1, jitter = 0, gap = 1, playing = 1 },
		CashPickup = {
			asset = "cashPickup",
			group = "SFX",
			volume = 0.9,
			speed = 1,
			jitter = 0,
			gap = 0.5,
			playing = 1,
		},
		-- Ore landing on the belt, heard near each dropper. Quiet, a little different each time, and at most four at
		-- once however many droppers there are.
		OreDrop = {
			asset = "oreDrop",
			group = "SFX",
			volume = 0.18,
			speed = 1.6,
			jitter = 0.15,
			gap = 0.12,
			playing = 4,
			range = 70,
		},
		Golden = {
			asset = "golden",
			group = "SFX",
			volume = 0.6,
			speed = 1.5,
			jitter = 0,
			gap = 0.5,
			playing = 1,
			range = 120,
		},
		Boost = { asset = "boost", group = "SFX", volume = 0.9, speed = 1, jitter = 0, gap = 0.5, playing = 1 },
		Climb = { asset = "climb", group = "SFX", volume = 0.6, speed = 1, jitter = 0, gap = 0.5, playing = 1 },
		Click = { asset = "click", group = "UI", volume = 0.6, speed = 1, jitter = 0.05, gap = 0.05, playing = 3 },
		-- Sharp on purpose: a short gritty buzz, played a little fast and loud.
		Denied = { asset = "denied", group = "UI", volume = 1, speed = 1.2, jitter = 0, gap = 0.4, playing = 1 },
	},
	music = {
		Tier1 = { asset = "tier1", volume = 1 },
	},
	-- The track that plays from the start. Per-tier music joins when tier 2 has its own track.
	startMusic = "Tier1",
	-- How often the client looks for droppers that just made an item, to play OreDrop.
	dropChecksPerSecond = 10,
}

return Audio
