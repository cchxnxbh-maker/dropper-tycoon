--!strict
-- Assets: every sound, image or model ID the game uses, in one place (plan section 4.6, ADR 0032). Swapping the game's
-- sound is editing this file: change an ID and nothing else moves. `Config/Audio.luau` says how loud and how often each
-- one plays.
--
-- Every sound here is free for any experience to use: uploaded by Roblox itself, or from the Pro Sound Effects library
-- Roblox licensed for all creators. A sound uploaded to someone else's account would be silent in this game, so a new
-- one must come from the Creator Store (creator "Roblox", or the sound effects library) or be uploaded by Daniel.
-- Built-in `rbxasset://sounds/` files are no longer shipped with the player, so none are used.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local id = Config.Assets.Sounds[Config.Audio.sounds.Purchase.asset]

local Types = require("../Types/Config")

local Assets: Types.Assets = {
	Sounds = {
		-- Roblox "RBLX UI Purchase": a machine or level bought.
		purchase = "rbxassetid://10066947742",
		-- Roblox "Roblox GUI Purchase": a perk bought.
		perk = "rbxassetid://17208380755",
		-- Roblox "Roblox UI Tonal Stinger": a goal done, a daily reward, offline pay, a new best climb.
		reward = "rbxassetid://15675043410",
		-- Roblox "victory.wav": a rebirth.
		rebirth = "rbxassetid://12222253",
		-- Roblox "Coin Transfer 01": a cash drop picked up.
		cashPickup = "rbxassetid://127645268874265",
		-- Pro Sound Effects "Drop Bronze Gear, Giant Coin, Dropped to Concrete": ore falling onto the belt.
		oreDrop = "rbxassetid://9125509158",
		-- Roblox "electronicpingshort.wav": a golden item reaching the collector.
		golden = "rbxassetid://12221990",
		-- Roblox "Roblox UI Whoosh 03": the clicker boost starting.
		boost = "rbxassetid://15674975792",
		-- Roblox "Roblox GUI Notification High": a climb finished.
		climb = "rbxassetid://17208361335",
		-- Roblox "Roblox UI Small Click": any button.
		click = "rbxassetid://15675032796",
		-- Roblox "Roblox GUI Call Decline": not enough cash or points.
		denied = "rbxassetid://17208214688",
	},
	Music = {
		-- Roblox "Roblox UI Loop Calm Music": tier 1, a calm loop under the factory.
		tier1 = "rbxassetid://15675069601",
	},
}

return Assets
