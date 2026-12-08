--!strict
-- Strings: all player-facing text, grouped by system and then by key (plan section 5.1). Code never writes a sentence a
-- player sees; it reads one from here, so wording changes in one place and translation can come later.
-- Read it through `Config`, which validates and freezes it.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local Config = require("../Config")
--     player:Kick(Config.Strings.Net.kicked)

local Types = require("../Types/Config")

local Strings: Types.Strings = {
	Net = {
		-- Shown when the server disconnects a player for sending far too many bad or rapid requests.
		kicked = "You were disconnected for sending too many requests. Please rejoin.",
	},
	Data = {
		-- Shown when the save could not be loaded in time, usually because Roblox's data stores are having trouble.
		loadFailed = "Your progress could not be loaded right now. Nothing was lost. Please rejoin in a minute.",
		-- Shown when this server is older than the build that last saved the player. Rejoining finds a newer server.
		newerSave = "This server is out of date for your progress. Please rejoin to reach an updated server.",
		-- Shown when the save failed its check. It is kept safe, unchanged, for the developer to look at.
		invalidSave = "Your progress could not be loaded, but it is safe and unchanged. Please rejoin later.",
		-- Shown when the player joined another server, which now holds their progress.
		sessionTaken = "Your progress was opened on another server, so this one has let it go. Please rejoin.",
	},
	Plot = {
		-- On the sign of a plot nobody has claimed yet.
		freeSign = "Free plot",
		-- On the sign of another player's plot. {name} is their display name.
		ownerSign = "{name}'s factory",
		-- On the sign of the player's own plot, as only they see it.
		yourSign = "Your factory",
		-- Under the owner line on every sign. {number} is the plot's number, 1 to 6.
		number = "Plot {number}",
		-- Shown when every plot is taken. Max Players should prevent this; it is the safety net.
		serverFull = "This server has no free plot. Please rejoin to find another server.",
	},
	-- Machine names, shown on purchase pads. Each buildable's key is its ID with a lowercase first letter.
	Buildables = {
		starterConveyor = "Conveyor",
		basicCollector = "Collector",
		coalDropper = "Coal Dropper",
		copperDropper = "Copper Dropper",
		washer = "Washer",
		tinDropper = "Tin Dropper",
		ironDropper = "Iron Dropper",
		fastConveyor = "Fast Conveyor",
		sorter = "Sorter",
		silverDropper = "Silver Dropper",
		polisher = "Polisher",
		goldDropper = "Gold Dropper",
		smelter = "Smelter",
		bigCollector = "Big Collector",
		emeraldDropper = "Emerald Dropper",
		painter = "Painter",
		rubyDropper = "Ruby Dropper",
		engraver = "Engraver",
		turboConveyor = "Turbo Conveyor",
		sapphireDropper = "Sapphire Dropper",
		plater = "Plater",
		diamondDropper = "Diamond Dropper",
		crystallizer = "Crystallizer",
		megaCollector = "Mega Collector",
	},
	-- Perk names and what each level does, in the perk shop (ADR 0028). Each perk's key is its ID with a lowercase first
	-- letter; the line under it adds "Info" and says what one level gives, in total. {value} is that level's number,
	-- as `Perks.shown` turns it into what a player reads (a multiplier, a percentage or cash).
	Perks = {
		incomeBoost = "Income Boost",
		incomeBoostInfo = "Income x{value}",
		fasterDroppers = "Faster Droppers",
		fasterDroppersInfo = "Droppers {value}% faster",
		headStart = "Head Start",
		headStartInfo = "Start with ${value}",
		bargainBuilder = "Bargain Builder",
		bargainBuilderInfo = "Prices {value}% lower",
		pointBooster = "Point Booster",
		pointBoosterInfo = "+{value}% rebirth points",
		-- {value} is hours, {value} below is a percentage (ADR 0029).
		longerOffline = "Longer Offline",
		longerOfflineInfo = "Away pay up to {value}h",
		betterOfflineRate = "Better Offline Rate",
		betterOfflineRateInfo = "Away pay at {value}%",
	},
	-- Rebirth and the perk shop (ADR 0010, ADR 0028). Amounts are formatted cash.
	Rebirth = {
		-- The HUD button that opens the rebirth screen, before a rebirth is allowed. {percent} of the way there.
		buttonLocked = "Rebirth {percent}%",
		-- The same button once a rebirth is allowed. {points} it would pay.
		buttonReady = "Rebirth! +{points} pts",
		title = "Rebirth",
		-- How rebirth works, under the title.
		explain = "Trade your cash and machines for prestige points. Points and perks stay forever.",
		-- Before a rebirth is allowed. {earned} and {needed} are formatted cash.
		locked = "Earn ${needed} this rebirth to unlock it (${earned} so far)",
		-- Once it is allowed. {points} it would pay.
		ready = "Rebirth now for +{points} prestige points",
		-- The button that rebirths. The first press arms it; a second press within a few seconds goes ahead.
		confirm = "Rebirth",
		confirmAgain = "Click again to rebirth",
		-- The player's unspent points and their rebirths so far.
		points = "Prestige points: {points}",
		rebirths = "Rebirths: {count}",
		shop = "Perk shop",
		-- A perk row. {name}, {level} and {max} levels.
		perkLevel = "{name}  Lv {level}/{max}",
		-- A perk row's button. {cost} in points.
		perkBuy = "{cost} pts",
		perkMax = "Max",
		-- The line under a perk's name: what its next level gives, or at the top level what it gives now. {text} is
		-- the perk's info line.
		perkNext = "Next: {text}",
		perkMaxed = "Maxed: {text}",
		-- A perk that needs another first. {name} of the other perk and its {level}.
		perkNeeds = "Needs {name} Lv {level}",
		close = "Close",
		-- Shown after a rebirth. {points} it paid.
		reborn = "Reborn! +{points} prestige points",
		-- Shown after a perk is bought. {name} and the new {level}.
		perkBought = "{name} is now level {level}!",
		notEnoughPoints = "Not enough prestige points yet",
	},
	Purchase = {
		-- Under a machine's name on its pad. {price} is the formatted price.
		price = "${price}",
		-- On the pad of a free machine.
		free = "Free",
		-- On the pad of an owned machine, which sells its next level (ADR 0023). {name} is the machine's name and
		-- {level} the level the pad sells.
		upgrade = "{name} Lv {level}",
		-- Shown briefly when the player steps on a pad they cannot afford yet.
		notEnoughCash = "Not enough cash yet",
		-- The head of the arrow over the cheapest pad the player can pay for now.
		arrow = "▼",
	},
	-- The active bonuses (ADR 0024). Amounts are formatted cash.
	Bonus = {
		-- The Boost button while the meter fills. {clicks} so far of {needed}.
		boostButton = "Boost {clicks}/{needed}",
		-- The Boost button while the boost runs. {seconds} left.
		boostActive = "x{multiplier} for {seconds}s",
		-- The Boost button while it cools down after a boost (ADR 0031). {time} like 1:05.
		boostCooldown = "Boost in {time}",
		boostStarted = "Boost! Income x{multiplier}",
		dropPaid = "Cash drop! +${amount}",
		-- The symbol on both faces of a cash drop's coin.
		coinSymbol = "$",
		parkourPaid = "Parkour reward! +${amount}",
		parkourReady = "Parkour reward ready: climb the tower in the middle!",
		-- {time} like 12:34.
		parkourWait = "Next parkour reward in {time}",
		parkourFinished = "{name} reached the top of the parkour!",
		-- The running parkour timer on the HUD (ADR 0025). {time} like 41.2.
		parkourTimer = "Climb: {time}s",
		-- Shown to the climber at the top. {time} like 41.2.
		parkourTime = "You climbed it in {time}s",
		parkourBest = "New best: {time}s!",
		-- Shown to everyone. {name} is the climber's display name.
		parkourRecord = "{name} set a server record: {time}s!",
	},
	Goals = {
		-- Heading of the goals list on the HUD (ADR 0025).
		title = "Goals",
		-- One goal, by kind. {target} is the formatted number to reach.
		machines = "Own {target} machines",
		levels = "Buy {target} machine levels",
		income = "Reach ${target}/s",
		cash = "Save up ${target}",
		parkour = "Climb the parkour tower",
		-- Under a goal. {value} and {target} are formatted numbers.
		progress = "{value} / {target}",
		-- Shown when a goal is done. {amount} is the formatted reward.
		done = "Goal done! +${amount}",
		allDone = "Every goal done!",
	},
	Effects = {
		-- Floating up from the collector each second (ADR 0025). {amount} is the formatted cash.
		pop = "+${amount}",
	},
	Daily = {
		-- Shown when the daily reward is paid. {day} is the streak length, {amount} the formatted reward.
		paid = "Day {day} login streak! +${amount}",
	},
	-- The welcome-back screen (ADR 0029), shown once when a player returns and their factory earned while away.
	Offline = {
		title = "Welcome back!",
		-- Above the amount.
		earned = "Your factory made",
		-- {amount} is the formatted cash paid.
		amount = "+${amount}",
		-- {away} is how long the player was gone, like 3h 12m.
		away = "You were away {away}",
		-- How the pay works, so the perks make sense. {cap} like 2h, {rate} a percentage.
		rules = "Pays up to {cap} at {rate}%",
		close = "Back to work!",
		-- Durations. {hours} and {minutes} are whole numbers.
		hours = "{hours}h {minutes}m",
		wholeHours = "{hours}h",
		minutes = "{minutes}m",
	},
	-- The settings screen (ADR 0033).
	Settings = {
		-- The HUD button that opens it.
		button = "Settings",
		title = "Settings",
		master = "Master volume",
		music = "Music",
		sfx = "Sound effects",
		ui = "Button clicks",
		-- A volume or size. {value} is a whole percentage.
		percent = "{value}%",
		down = "-",
		up = "+",
		uiScale = "Menu size",
		smaller = "<",
		bigger = ">",
		reducedEffects = "Reduced effects",
		-- Under the reduced effects row: what turning it on takes away.
		reducedEffectsInfo = "No camera shake, sparks or floating cash",
		on = "On",
		off = "Off",
		-- The build, at the bottom. {version} like 0.3.0.
		version = "Version {version}",
		close = "Close",
	},
	Tutorial = {
		-- Above the step's text. {index} and {count} are whole numbers.
		progress = "Step {index} of {count}",
		skip = "Skip",
		-- One line per step, keyed by the step's ID with a small first letter (`Engagement.tutorial`). Short, because
		-- the glowing line and arrow do most of the telling.
		belt = "Walk onto the glowing pad to build a belt",
		furnace = "Build the furnace. It turns ore into cash",
		dropper = "Build a dropper. It drops ore onto the belt",
		upgrade = "Cash! Step on the dropper's pad to upgrade it",
		nextDropper = "Save up and buy a second dropper",
		-- Shown for a few seconds after the last step.
		finished = "You're a foundry boss! Keep building",
	},
	Leaderboard = {
		title = "Top factories",
		-- Column headings.
		name = "Player",
		income = "Income",
		best = "Parkour",
		-- A cell. {rate} is formatted cash per second, {time} seconds like 41.2.
		rate = "${rate}/s",
		time = "{time}s",
		-- A player who has not climbed yet.
		none = "-",
		-- Under the table. {name} and {time} as above.
		record = "Server record: {name}, {time}s",
		noRecord = "No server record yet",
	},
	Hud = {
		-- The cash counter. {cash} is the formatted amount.
		cash = "${cash}",
		-- Under the cash counter. {rate} is the formatted cash per second.
		rate = "+${rate}/s",
		-- The same while a boost runs: the rate already multiplied, and the multiplier, so the counter and the rate agree.
		rateBoosted = "+${rate}/s (x{multiplier})",
	},
	DevPanel = {
		-- Heading of the developer panel, seen only in Studio and by the allowed accounts.
		title = "Dev panel",
		-- The saved test counter. {value} is its current value.
		counter = "Test counter: {value}",
		-- The button that adds one to the test counter.
		addCounter = "Add 1",
		-- The button that adds test cash. {amount} is how much.
		giveCash = "Give ${amount}",
		-- The button that sells back every machine and sets cash to zero, to test the start again.
		resetFactory = "Reset factory",
		-- Adds the cash a rebirth needs, so rebirth can be tested at once (ADR 0028).
		fillRebirth = "Unlock rebirth",
		-- Resets the factory and cash and starts the new-player tutorial again (ADR 0030).
		replayTutorial = "Replay tutorial",
		-- Takes away every prestige point, perk and rebirth, to test the shop from the start.
		resetPrestige = "Reset prestige",
		-- Pays offline earnings as if the player had been away, to see the welcome-back screen (ADR 0029).
		testOffline = "Test away pay",
	},
}

return Strings
