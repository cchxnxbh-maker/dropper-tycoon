--!strict
-- Assets: every sound, image or model ID the game uses, in one place (plan section 4.6, ADR 0032). Swapping the game's
-- sound is editing this file: change an ID and nothing else moves. `Config/Audio.luau` says how loud and how often each
-- one plays.
--
-- Every sound here is free for any experience to use: uploaded by Roblox itself, or from the sound effects and music
-- libraries Roblox licensed for all creators (Pro Sound Effects, and production music such as Juice Music and Magnetic Records). A sound uploaded to someone else's account would be silent in this game, so a new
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
		-- Roblox "Roblox UI Tonal Stinger": a daily reward, offline pay, the parkour prize, a new best climb.
		reward = "rbxassetid://15675043410",
		-- Pro Sound Effects "Synth Sparkle Tone, High Pitch Bell Tone, Ding 4", a short bright ding: a goal done.
		goal = "rbxassetid://9126073001",
		-- Roblox "victory.wav": a rebirth.
		rebirth = "rbxassetid://12222253",
		-- Juice Music "Double Or Quits (e)", a sting with money effects: a cash drop picked up.
		cashPickup = "rbxassetid://1839847256",
		-- Pro Sound Effects "Drop Bronze Gear, Giant Coin, Dropped to Concrete": ore falling onto the belt.
		oreDrop = "rbxassetid://9125509158",
		-- Roblox "electronicpingshort.wav": a golden item reaching the collector.
		golden = "rbxassetid://12221990",
		-- Juice Music "Powered Up Chimes": the clicker boost starting.
		boost = "rbxassetid://1839901345",
		-- Roblox "Roblox GUI Notification High": a climb finished.
		climb = "rbxassetid://17208361335",
		-- Roblox "Roblox UI Small Click": any button.
		click = "rbxassetid://15675032796",
		-- Pro Sound Effects "Alarm Buzzer 5", a short gritty buzz: not enough cash or points.
		denied = "rbxassetid://9113085764",
	},
	Music = {
		-- Magnetic Records "Chillin' at Home (alternate without fx)": a relaxed lofi hip-hop beat, 2.5 minutes.
		tier1 = "rbxassetid://9042666762",
	},
}

return Assets
