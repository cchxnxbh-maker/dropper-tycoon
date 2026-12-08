--!strict
-- Types/Config: the shape of every config file (plan section 5.1). A missing or misspelled field in a config file fails
-- type analysis against these; ranges and cross-file rules are checked by `Config/Schema.luau`.
--
-- State owned: none. Types only.
--
-- Usage:
--     local Types = require("../Types/Config")
--     local Tuning: Types.Tuning = { Timing = { simRate = 10, maxCatchUpSteps = 5 } }

local Log = require("../Util/Log")

export type LogLevel = Log.Level

export type Build = {
	-- Semantic version shown in the settings screen and on every log line, such as "0.3.0".
	version: string,
	-- Place ID of the Dev experience's place. In Studio, only this place may use real data stores.
	devPlaceId: number,
}

export type Flags = {
	-- Feature switches by name. A risky feature ships switched off and is switched on in a later publish.
	Features: { [string]: boolean },
	-- Log levels: the default, and per-tag overrides by system name.
	Log: { default: LogLevel, tags: { [string]: LogLevel } },
}

export type Tuning = {
	Timing: {
		simRate: number,
		maxCatchUpSteps: number,
	},
	Sync: {
		cashPerSecond: number,
		cashSaveSeconds: number,
		-- The cash counter: a predicted gap up to this share eases over `cashEaseSeconds`; a bigger one snaps.
		cashEaseShare: number,
		cashEaseSeconds: number,
	},
	Network: {
		maxStringLength: number,
		maxTableDepth: number,
		maxTableEntries: number,
		strikeWindowSeconds: number,
		kickAfterStrikes: number,
		clientRateShare: number,
	},
}

export type Plots = {
	count: number,
	ringRadius: number,
	baseSize: number,
	baseThickness: number,
	spawnInset: number,
	spawnSize: number,
	padThickness: number,
	signWidth: number,
	signHeight: number,
	signThickness: number,
	signLift: number,
}

-- A point on a plot's ground, in studs from the plot's pivot. Negative z is towards the plot's front edge, where the
-- spawn pad and sign are; x runs across the plot.
export type PlotPoint = { x: number, z: number }

-- One machine a player can buy (plan section 5.1). Its ID is its file name and is saved in player data, so it never
-- changes. Its player-facing name is `Strings.Buildables[<id with a lowercase first letter>]`.
export type BuildableDef = {
	id: string,
	-- The kind decides what the machine does: a file in `Logic/Kinds/`, such as "Dropper".
	kind: string,
	-- The tier it belongs to. Phase 1 has only tier 1.
	tier: number,
	-- Cash it costs. 0 makes it free, which is how the first machines teach the pads.
	price: number,
	-- Buildables the player must own before this one's pad appears.
	requires: { string },
	-- The production line it joins. Phase 1 has one line, "Main".
	line: string,
	-- Numbers the kind reads. Each kind's file lists its own and their ranges.
	params: { [string]: number },
	-- Where its purchase pad sits on the plot. After it is bought, the same pad sells its next level. Machines on the
	-- belt (with an `at` param) leave it out: their pad sits beside the belt next to them (`FactoryLayout.padPoint`).
	pad: PlotPoint?,
	-- Cash for level 2. Each level after costs `Economy.levels.priceGrowth` times the one before. Absent for a machine
	-- that has no levels; only kinds with a `perLevel` param can have them.
	levelPrice: number?,
}

-- Where the factory sits on every plot, and the sizes of its machines and the colours of pads and items (Phase 1).
export type Factory = {
	-- The production line: a conveyor through `path`, a list of corners joined by straight runs along x or z, with the
	-- collector just past the last corner. Machines say how far along it they sit.
	line: { path: { PlotPoint }, height: number, width: number },
	collectorSize: number,
	dropperSize: number,
	dropperLift: number,
	upgraderClearance: number,
	postSize: number,
	itemSize: number,
	padSize: number,
	padThickness: number,
	-- Gap between the belt's edge and the pads of machines on the belt.
	padGap: number,
	-- How far beyond a pad's edge a character may stand and still buy from it. Allows for lag.
	padReach: number,
	-- Seconds before standing on the same pad asks the server again.
	padRetrySeconds: number,
	-- Most box items one dropper may have on screen at once. Draw-side only; the server never counts parts.
	maxItemsPerDropper: number,
}

-- Cash rules (ADR 0009). Every number is a starting value for the balance pass.
export type Economy = {
	-- Cash never goes above this in one rebirth cycle (ADR 0009).
	maxCash: number,
	-- What the dev panel's Give cash button adds.
	devCashGift: number,
	-- Machine levels (ADR 0023): a bought machine's pad sells its next level, up to `maxLevel`.
	levels: {
		maxLevel: number,
		-- Each level costs this many times the one before.
		priceGrowth: number,
	},
	-- Golden items (ADR 0025): one drop in every `every` from each dropper is worth `multiplier` times as much.
	golden: { every: number, multiplier: number },
	-- Rebirth (ADR 0010, ADR 0028): trade the factory for prestige points once this cycle has earned `unlockCash`.
	rebirth: Rebirth,
	-- Offline earnings (ADR 0009, ADR 0029).
	offline: Offline,
	-- What `lune run balance` holds a fresh factory to. Buying is simulated with no walking time.
	pacing: {
		-- Longest wait allowed between two purchases, machines and levels alike.
		maxWaitSeconds: number,
		-- The average seconds between purchases must be at least this, so the player saves up between them (ADR 0031).
		minAverageWaitSeconds: number,
		-- Buying every machine (not every level) must take between these. The fun gate asks for 20 minutes of play.
		minTotalMinutes: number,
		maxTotalMinutes: number,
	},
}

-- Rebirth rules (ADR 0010, ADR 0028). Every number is a starting value for the balance pass.
export type Rebirth = {
	-- Cash this cycle must earn before a rebirth is allowed.
	unlockCash: number,
	-- Prestige points in all: floor(pointScale * sqrt(lifetime cash / pointUnit)). A rebirth pays the difference from
	-- the points already awarded.
	pointScale: number,
	pointUnit: number,
	-- The balance tool's targets: the first rebirth unlocks between these, in simulated minutes with no walking, and
	-- `cycles` cycles in a row, buying the cheapest perks first, never reach `Economy.maxCash`.
	firstMinutes: { min: number, max: number },
	cycles: number,
}

-- Offline earnings (ADR 0009, ADR 0029). Every number is a starting value for the balance pass.
export type Offline = {
	-- Away time paid for at most, in hours, before the Longer Offline perk.
	capHours: number,
	-- Share of the factory's income paid while away, before the Better Offline Rate perk.
	rate: number,
	-- Shorter absences pay nothing, so a quick rejoin shows no screen.
	minSeconds: number,
	-- How often a playing player's "last seen" time is saved.
	stampSeconds: number,
	-- The away time the dev panel's test button pays for.
	devAwaySeconds: number,
}

-- What a perk does (ADR 0028). Each level's value replaces the last one's; perks with the same effect multiply, except
-- "startCash", which adds.
--   income: factory income is multiplied by the value.
--   dropperSpeed: dropper intervals are multiplied by the value (0.9 is 10% shorter).
--   startCash: each cycle starts with this much cash.
--   discount: machine and level prices are multiplied by the value.
--   points: prestige points from a rebirth are multiplied by the value.
--   offlineCap: the offline cap in hours is multiplied by the value (ADR 0029).
--   offlineRate: the offline rate is multiplied by the value (ADR 0029).
export type PerkEffect = "income" | "dropperSpeed" | "startCash" | "discount" | "points" | "offlineCap" | "offlineRate"

-- One perk in the shop (ADR 0010, ADR 0028). Its ID is its file name and is saved with its level, so it never changes.
-- Its name is `Strings.Perks[<id with a lowercase first letter>]`, and what it does is the same key plus "Info".
export type PerkDef = {
	id: string,
	-- Place in the shop, lowest first.
	order: number,
	effect: PerkEffect,
	-- The effect's value at each level, level 1 first. The perk has as many levels as values.
	values: { number },
	-- Prestige points for each level, level 1 first; as many as `values`.
	costs: { number },
	-- Another perk that must reach a level before this one can be bought.
	requires: { perk: string, level: number }?,
}

-- Active bonuses (ADR 0024): cash drops on the plot, the clicker boost and the parkour course. Every number is a
-- starting value for the balance pass.
export type Bonus = {
	drops: {
		-- A new drop appears this many seconds after the last one was taken or vanished, picked between the two.
		minSeconds: number,
		maxSeconds: number,
		-- A drop pays this many seconds of the factory's income, and never less than `minCash`.
		worthSeconds: number,
		minCash: number,
		-- An untouched drop vanishes after this long.
		lifeSeconds: number,
		-- Side length of the drop and its height above the plot.
		size: number,
		height: number,
		-- A character may be this far from the drop's centre and still take it, to allow for lag.
		reach: number,
		-- Drops keep at least this far from the plot's edges.
		inset: number,
	},
	boost: {
		-- Clicks that fill the meter. A full meter starts the boost and empties.
		clicks: number,
		-- The factory pays this many times as much while the boost lasts.
		multiplier: number,
		seconds: number,
		-- After a boost ends, the meter takes no clicks for this long (ADR 0031).
		cooldownSeconds: number,
	},
	parkour: {
		-- Where the course stands, in world studs from the origin: the middle of the ring of plots.
		centre: PlotPoint,
		-- Platforms spiral up around the centre: how many, how far out, how far apart in degrees, and how high.
		count: number,
		radius: number,
		angleStep: number,
		firstHeight: number,
		rise: number,
		platformSize: number,
		platformThickness: number,
		-- The last platform is bigger and holds the finish.
		finishSize: number,
		-- A character may be this far from the finish platform's top centre and still claim the reward.
		reach: number,
		-- The reward pays this many seconds of the factory's income, never less than `minCash`, and can be claimed
		-- again after `cooldownSeconds`.
		worthSeconds: number,
		minCash: number,
		cooldownSeconds: number,
		-- The climb timer: a faster climb is not believed, and an older timer is dropped.
		minSeconds: number,
		timerMaxSeconds: number,
	},
}

-- A reward of some seconds of the factory's income, never less than `minCash`.
export type Reward = { worthSeconds: number, minCash: number }

export type GoalKind = "machines" | "levels" | "income" | "cash" | "parkour"

-- One goal on the HUD's list (ADR 0025). The ID is saved once the goal is done.
export type Goal = { id: string, kind: GoalKind, target: number, reward: Reward }

-- What finishes a tutorial step (ADR 0030): owning the machine, or raising it to `level`.
export type TutorialStepKind = "owns" | "level"

-- One step of the new-player tutorial. The guide points at `buildable`'s pad. Its text is
-- `Strings.Tutorial[<id with a small first letter>]`.
export type TutorialStep = { id: string, kind: TutorialStepKind, buildable: string, level: number? }

-- Goals, the daily streak, the leaderboard, purchase effects (ADR 0025) and the tutorial (ADR 0030).
export type Engagement = {
	shownGoals: number,
	goals: { Goal },
	goalChecksPerSecond: number,
	daily: { rewards: { Reward }, delaySeconds: number },
	leaderboard: {
		centre: PlotPoint,
		width: number,
		height: number,
		lift: number,
		rows: number,
		updateSeconds: number,
	},
	effects: {
		particles: number,
		particleColor: string,
		shakeStuds: number,
		shakeSeconds: number,
		popSeconds: number,
		popRise: number,
	},
	tutorial: {
		steps: { TutorialStep },
		checksPerSecond: number,
		finishSeconds: number,
	},
}

-- How the world, the plots and the machines look (ADR 0027).
export type Range = { min: number, max: number }
export type Art = {
	colors: {
		frame: string,
		belt: string,
		steel: string,
		brick: string,
		trim: string,
		ground: string,
		plaza: string,
		path: string,
		trunk: string,
		leaves: { string },
		rock: { string },
		lamp: string,
	},
	signals: { pad: string, padLocked: string, arrow: string, golden: string, item: string },
	fallbacks: { conveyor: string, collector: string, dropper: string, upgrader: string },
	accents: { [string]: string },
	conveyor: { beltThickness: number, railThickness: number, railRise: number },
	dropper: { bandHeight: number, nozzleScale: number, nozzleLength: number, oreScale: number },
	upgrader: {
		beamThickness: number,
		beamTransparency: number,
		footSize: number,
		footHeight: number,
		lightRange: number,
		lightBrightness: number,
	},
	collector: {
		rimThickness: number,
		rimRise: number,
		chimneyWidth: number,
		chimneyHeight: number,
		lightRange: number,
		lightBrightness: number,
	},
	plot: {
		trimWidth: number,
		stripeLength: number,
		hazardDark: string,
		platesPerSide: number,
		plateThickness: number,
		plateGap: number,
		plateColors: { string },
		plateMaterial: string,
		bollardSize: number,
		bollardHeight: number,
		slab: string,
		spawn: string,
		sign: string,
	},
	sign: {
		postWidth: number,
		footSize: number,
		footHeight: number,
		frameWidth: number,
		capHeight: number,
		lampSize: number,
		lightRange: number,
		lightBrightness: number,
	},
	pads: {
		frameWidth: number,
		frameRise: number,
		cornerSize: number,
		material: string,
		lockedMaterial: string,
		labelWidth: number,
		labelHeight: number,
		labelLift: number,
		labelDistance: number,
	},
	coin: {
		color: string,
		material: string,
		thickness: number,
		spinDegreesPerSecond: number,
		bobStuds: number,
		bobSeconds: number,
		lightRange: number,
		lightBrightness: number,
		symbolColor: string,
	},
	tower: {
		platformColors: { string },
		platformMaterial: string,
		start: string,
		finish: string,
		finishMaterial: string,
		edgeWidth: number,
		edgeThickness: number,
		rimWidth: number,
		rimHeight: number,
		rimColor: string,
		columnRadius: number,
		columnOverhang: number,
		bandEvery: number,
		bandHeight: number,
		bandWidth: number,
		plinthHeight: number,
		plinthWidth: number,
		beaconSize: number,
		beaconColor: string,
		beaconRange: number,
		beaconBrightness: number,
		flagHeight: number,
		flagWidth: number,
		flagDepth: number,
		flagColor: string,
	},
	board: {
		color: string,
		postWidth: number,
		footSize: number,
		footHeight: number,
		frameWidth: number,
		capHeight: number,
		lampSize: number,
		lightRange: number,
		lightBrightness: number,
		titleColor: string,
		headerColor: string,
		stripeColor: string,
		rankColors: { string },
	},
	items: { materials: { string }, refinedAfter: number, polishedAfter: number, spinPerStud: number },
	meadow: {
		seed: number,
		spread: Range,
		flowerClusters: number,
		flowersPerCluster: number,
		clusterRadius: number,
		flowerSize: number,
		flowerHeight: number,
		stemColor: string,
		flowerColors: { string },
	},
	horizon: {
		seed: number,
		hills: number,
		hillSize: Range,
		hillRadius: Range,
		hillSink: number,
		mountains: number,
		mountainSize: Range,
		mountainRadius: Range,
		mountainHeight: number,
		mountainLength: Range,
		snowShare: number,
		colors: { hill: { string }, mountain: { string }, snow: string },
	},
	sky: { cloudCover: number, cloudDensity: number, cloudColor: string },
	ui: {
		colors: {
			panel: string,
			panelTop: string,
			rim: string,
			text: string,
			mutedText: string,
			textStroke: string,
			cash: string,
			button: string,
			buttonBottom: string,
			buttonText: string,
			signText: string,
			sliderTrack: string,
			sliderFill: string,
		},
		fonts: { body: string, heading: string },
		panelTransparency: number,
		cornerRadius: number,
		padding: number,
		rimThickness: number,
		textStrokeThickness: number,
		textSizeMin: number,
		textSizeMax: number,
		textSizeBig: number,
	},
	-- The tutorial's guide (ADR 0030): the line from the player to the next pad, and the arrow over that pad.
	guide: {
		color: string,
		beamWidth: number,
		beamTransparency: number,
	},
	scenery: {
		groundSize: number,
		terrainLift: number,
		terrainDepth: number,
		terrainMargin: number,
		groundLift: number,
		pavingThickness: number,
		plazaRadius: number,
		pathWidth: number,
		lampsPerPath: number,
		lampHeight: number,
		lampRange: number,
		lampBrightness: number,
		lampSize: number,
		seed: number,
		trees: number,
		rocks: number,
		innerRadius: number,
		outerRadius: number,
		clearance: number,
		treeHeight: Range,
		rockSize: Range,
	},
}

-- Sound, image and model IDs (plan section 4.6, ADR 0032). Sounds and music by key; `Config/Audio.luau` names the key
-- each sound row plays.
export type Assets = { Sounds: { [string]: string }, Music: { [string]: string } }

-- One sound the game plays (ADR 0032): which asset, which group's volume it follows, how loud and fast, and its caps.
-- `gap` is the fewest seconds between two starts and `playing` the most copies heard at once. `jitter` varies the
-- speed by up to that share each time, so a repeated sound does not drone. `range` makes it a sound in the world,
-- heard up to that many studs away; without it the sound plays flat, like a UI sound.
export type SoundRow = {
	asset: string,
	group: string,
	volume: number,
	speed: number,
	jitter: number,
	gap: number,
	playing: number,
	range: number?,
}

-- A looping music track (ADR 0032).
export type MusicRow = { asset: string, volume: number }

-- Sound groups, sounds and music (plan section 4.6, ADR 0032). Group volumes multiply under `master`.
export type Audio = {
	master: number,
	groups: { [string]: number },
	sounds: { [string]: SoundRow },
	music: { [string]: MusicRow },
	startMusic: string,
	dropChecksPerSecond: number,
}

-- The settings screen (ADR 0033): the volume slider's step in percent, the UI sizes offered in percent, the most of
-- the screen one panel may cover, and the seconds between saves.
export type Settings = {
	volumeStep: number,
	uiScales: { number },
	screenRoom: number,
	saveSeconds: number,
}

-- Player-facing text: system name, then key, then the text.
export type Strings = { [string]: { [string]: string } }

-- Everything the loader returns. Registries map an entry's ID (its file name) to its definition.
export type Config = {
	Build: Build,
	Flags: Flags,
	Tuning: Tuning,
	Plots: Plots,
	Factory: Factory,
	Art: Art,
	Economy: Economy,
	Bonus: Bonus,
	Engagement: Engagement,
	Assets: Assets,
	Audio: Audio,
	Settings: Settings,
	Strings: Strings,
	Buildables: { [string]: BuildableDef },
	Perks: { [string]: PerkDef },
}

return {}
