--!strict
-- Schema: the rules every config file must pass (plan section 5.2, guard 2; ADR 0017).
--
-- Type analysis already catches a missing or misspelled field. These rules catch what types cannot: numbers out of
-- range, unknown log levels, a malformed version, registry entries whose ID does not match their file, plots that would
-- overlap, machine params that break their kind's rule, requirements that are missing or loop, machines without a
-- name, a factory that does not fit on the plot, and perks whose levels, costs or requirement do not add up. The loader runs them at startup in Roblox, and
-- `lune run validate-config` runs them in the check, so a bad value fails both places with the same message.
--
-- State owned: none. The ranges below are limits on what is sensible, not tuning values.
--
-- Usage:
--     local problems = Schema.validate(require("./Sources"))
--     if #problems > 0 then error(Schema.report(problems)) end

local FactoryLayout = require("../Logic/FactoryLayout")
local KindTypes = require("../Logic/KindTypes")
local Kinds = require("../Logic/Kinds")
local Log = require("../Util/Log")
local ParkourLayout = require("../Logic/ParkourLayout")
local Perks = require("../Logic/Perks")
local PlotArt = require("../Logic/PlotArt")
local PlotLayout = require("../Logic/PlotLayout")
local PropArt = require("../Logic/PropArt")
local Purchase = require("../Logic/Purchase")
local Scenery = require("../Logic/Scenery")
local Settings = require("../Logic/Settings")
local TowerArt = require("../Logic/TowerArt")
local Tutorial = require("../Logic/Tutorial")
local Validate = require("../Logic/Validate")

-- A plain string list for the rule, copied from Log so the two can never disagree.
local LEVELS: { string } = {}
for _, name in Log.LEVELS do
	table.insert(LEVELS, name)
end

local level = Validate.string({ oneOf = LEVELS })
local color = Validate.string({ pattern = "^#%x%x%x%x%x%x$", hint = "like #6E9A5A (a # and six hex digits)" })
local studs = Validate.number({ min = 1, max = 1000 })
local reward = Validate.record({
	worthSeconds = Validate.number({ min = 0, max = 86400 }),
	minCash = Validate.number({ min = 0, max = 1e15 }),
})
local sound = Validate.string({ pattern = "^rbxassetid://%d+$", hint = "like rbxassetid://123" })
local assetKey = Validate.string({ pattern = "^%l%w*$", hint = "like oreDrop (camelCase)", maxLength = 40 })
-- Art sizes (ADR 0027): a fraction of a stud up to a few, a share of something from 0 to 1, a count of things to
-- scatter, and a range of sizes.
local small = Validate.number({ min = 0, max = 20 })
local share = Validate.number({ min = 0, max = 1 })
local count = Validate.number({ integer = true, min = 0, max = 500 })
local range = Validate.record({ min = studs, max = studs })
-- Roblox enum names for materials and fonts, like Metal or FredokaOne. Lune cannot see Roblox's enums, so Studio
-- reports a misspelt one at startup (`UI/Kit/Theme`, `PlotService/Builder`).
local material = Validate.string({ pattern = "^%u%a+$", hint = "a Roblox material name, like Metal" })
local font = Validate.string({ pattern = "^%u%w+$", hint = "a Roblox font name, like GothamBold" })
local pixels = Validate.number({ min = 0, max = 100 })
-- How far out from the middle of the map scenery may stand, in studs.
local distance = Validate.number({ min = 0, max = 2000 })
local point = Validate.record({
	x = Validate.number({ min = -1000, max = 1000 }),
	z = Validate.number({ min = -1000, max = 1000 }),
})

-- Every kind with a file in `Logic/Kinds/`, sorted.
local KIND_NAMES: { string } = {}
for name in Kinds do
	table.insert(KIND_NAMES, name)
end
table.sort(KIND_NAMES)

local rules = Validate.record({
	Build = Validate.record({
		version = Validate.string({ pattern = "^%d+%.%d+%.%d+$", hint = "like 1.2.3 (three whole numbers)" }),
		devPlaceId = Validate.number({ integer = true, min = 1 }),
	}),
	Flags = Validate.record({
		Features = Validate.map(
			Validate.string({ pattern = "^%l%w*$", hint = "like offlineEarnings (camelCase)" }),
			Validate.boolean()
		),
		Log = Validate.record({
			default = level,
			tags = Validate.map(Validate.string({ pattern = "^%u%w*$", hint = "like Purchase (PascalCase)" }), level),
		}),
	}),
	Tuning = Validate.record({
		Timing = Validate.record({
			simRate = Validate.number({ integer = true, min = 1, max = 60 }),
			maxCatchUpSteps = Validate.number({ integer = true, min = 1, max = 30 }),
		}),
		Sync = Validate.record({
			cashPerSecond = Validate.number({ min = 0.5, max = 30 }),
			cashSaveSeconds = Validate.number({ min = 0.1, max = 60 }),
			cashEaseShare = Validate.number({ min = 0, max = 0.5 }),
			cashEaseSeconds = Validate.number({ min = 0.01, max = 5 }),
		}),
		Network = Validate.record({
			maxStringLength = Validate.number({ integer = true, min = 16, max = 10000 }),
			maxTableDepth = Validate.number({ integer = true, min = 1, max = 8 }),
			maxTableEntries = Validate.number({ integer = true, min = 1, max = 1000 }),
			strikeWindowSeconds = Validate.number({ min = 1, max = 3600 }),
			kickAfterStrikes = Validate.number({ integer = true, min = 5, max = 10000 }),
			clientRateShare = Validate.number({ min = 0.1, max = 1 }),
		}),
	}),
	-- The outer limits keep every plot within the plan's world size and the server within Roblox's player limit.
	Plots = Validate.record({
		count = Validate.number({ integer = true, min = 1, max = 50 }),
		ringRadius = Validate.number({ min = 0, max = 2000 }),
		baseSize = studs,
		baseThickness = Validate.number({ min = 0.2, max = 20 }),
		spawnInset = studs,
		spawnSize = studs,
		padThickness = Validate.number({ min = 0.05, max = 20 }),
		signWidth = studs,
		signHeight = studs,
		signThickness = Validate.number({ min = 0.05, max = 20 }),
		signLift = Validate.number({ min = 0, max = 100 }),
	}),
	Factory = Validate.record({
		line = Validate.record({
			path = Validate.list(point),
			height = Validate.number({ min = 0.5, max = 100 }),
			width = Validate.number({ min = 0.5, max = 50 }),
		}),
		collectorSize = studs,
		dropperSize = Validate.number({ min = 0.5, max = 50 }),
		dropperLift = Validate.number({ min = 0, max = 100 }),
		upgraderClearance = Validate.number({ min = 1, max = 100 }),
		postSize = Validate.number({ min = 0.2, max = 10 }),
		itemSize = Validate.number({ min = 0.2, max = 10 }),
		padSize = studs,
		padThickness = Validate.number({ min = 0.05, max = 20 }),
		padGap = Validate.number({ min = 0, max = 50 }),
		padReach = Validate.number({ min = 0, max = 50 }),
		padRetrySeconds = Validate.number({ min = 0.5, max = 10 }),
		maxItemsPerDropper = Validate.number({ integer = true, min = 1, max = 500 }),
	}),
	-- ADR 0027: the look of the world, plots and machines.
	Art = Validate.record({
		colors = Validate.record({
			frame = color,
			belt = color,
			steel = color,
			brick = color,
			trim = color,
			ground = color,
			plaza = color,
			path = color,
			trunk = color,
			leaves = Validate.list(color),
			rock = Validate.list(color),
			lamp = color,
		}),
		signals = Validate.record({ pad = color, padLocked = color, arrow = color, golden = color, item = color }),
		fallbacks = Validate.record({ conveyor = color, collector = color, dropper = color, upgrader = color }),
		accents = Validate.map(Validate.string({ pattern = "^%u%w*$", hint = "a buildable ID" }), color),
		conveyor = Validate.record({ beltThickness = small, railThickness = small, railRise = small }),
		dropper = Validate.record({
			bandHeight = small,
			nozzleScale = share,
			nozzleLength = small,
			oreScale = share,
		}),
		upgrader = Validate.record({
			beamThickness = small,
			beamTransparency = share,
			footSize = small,
			footHeight = small,
			lightRange = studs,
			lightBrightness = Validate.number({ min = 0, max = 10 }),
		}),
		collector = Validate.record({
			rimThickness = small,
			rimRise = small,
			chimneyWidth = small,
			chimneyHeight = studs,
			lightRange = studs,
			lightBrightness = Validate.number({ min = 0, max = 10 }),
		}),
		plot = Validate.record({
			trimWidth = small,
			stripeLength = small,
			hazardDark = color,
			platesPerSide = Validate.number({ integer = true, min = 1, max = 40 }),
			plateThickness = small,
			plateGap = small,
			plateColors = Validate.list(color),
			plateMaterial = material,
			bollardSize = small,
			bollardHeight = small,
			slab = color,
			spawn = color,
			sign = color,
		}),
		sign = Validate.record({
			postWidth = small,
			footSize = small,
			footHeight = small,
			frameWidth = small,
			capHeight = small,
			lampSize = small,
			lightRange = Validate.number({ min = 0, max = 60 }),
			lightBrightness = Validate.number({ min = 0, max = 10 }),
		}),
		pads = Validate.record({
			frameWidth = small,
			frameRise = small,
			cornerSize = small,
			material = material,
			lockedMaterial = material,
			labelWidth = small,
			labelHeight = small,
			labelLift = small,
			labelDistance = studs,
		}),
		coin = Validate.record({
			color = color,
			material = material,
			thickness = small,
			spinDegreesPerSecond = Validate.number({ min = 0, max = 1440 }),
			bobStuds = Validate.number({ min = 0, max = 10 }),
			bobSeconds = Validate.number({ min = 0.1, max = 30 }),
			lightRange = Validate.number({ min = 0, max = 60 }),
			lightBrightness = Validate.number({ min = 0, max = 10 }),
			symbolColor = color,
		}),
		tower = Validate.record({
			platformColors = Validate.list(color),
			platformMaterial = material,
			start = color,
			finish = color,
			finishMaterial = material,
			edgeWidth = small,
			edgeThickness = small,
			rimWidth = small,
			rimHeight = small,
			rimColor = color,
			columnRadius = small,
			columnOverhang = small,
			bandEvery = studs,
			bandHeight = small,
			bandWidth = small,
			plinthHeight = small,
			plinthWidth = small,
			beaconSize = small,
			beaconColor = color,
			beaconRange = Validate.number({ min = 0, max = 60 }),
			beaconBrightness = Validate.number({ min = 0, max = 10 }),
			flagHeight = small,
			flagWidth = small,
			flagDepth = small,
			flagColor = color,
		}),
		board = Validate.record({
			color = color,
			postWidth = small,
			footSize = small,
			footHeight = small,
			frameWidth = small,
			capHeight = small,
			lampSize = small,
			lightRange = Validate.number({ min = 0, max = 60 }),
			lightBrightness = Validate.number({ min = 0, max = 10 }),
			titleColor = color,
			headerColor = color,
			stripeColor = color,
			rankColors = Validate.list(color),
		}),
		items = Validate.record({
			materials = Validate.list(material),
			refinedAfter = Validate.number({ integer = true, min = 1, max = 50 }),
			polishedAfter = Validate.number({ integer = true, min = 1, max = 50 }),
			spinPerStud = Validate.number({ min = 0, max = 360 }),
		}),
		meadow = Validate.record({
			seed = Validate.number({ integer = true, min = 0, max = 4294967295 }),
			spread = Validate.record({ min = distance, max = distance }),
			flowerClusters = count,
			flowersPerCluster = Validate.number({ integer = true, min = 1, max = 20 }),
			clusterRadius = small,
			flowerSize = small,
			flowerHeight = small,
			stemColor = color,
			flowerColors = Validate.list(color),
		}),
		horizon = Validate.record({
			seed = Validate.number({ integer = true, min = 0, max = 4294967295 }),
			hills = count,
			hillSize = range,
			hillRadius = Validate.record({ min = distance, max = distance }),
			hillSink = share,
			mountains = count,
			mountainSize = range,
			mountainRadius = Validate.record({ min = distance, max = distance }),
			mountainHeight = Validate.number({ min = 0.1, max = 3 }),
			mountainLength = Validate.record({
				min = Validate.number({ min = 0.1, max = 5 }),
				max = Validate.number({ min = 0.1, max = 5 }),
			}),
			snowShare = share,
			colors = Validate.record({ hill = Validate.list(color), mountain = Validate.list(color), snow = color }),
		}),
		sky = Validate.record({ cloudCover = share, cloudDensity = share, cloudColor = color }),
		ui = Validate.record({
			colors = Validate.record({
				panel = color,
				panelTop = color,
				rim = color,
				text = color,
				mutedText = color,
				textStroke = color,
				cash = color,
				button = color,
				buttonBottom = color,
				buttonText = color,
				signText = color,
				sliderTrack = color,
				sliderFill = color,
			}),
			fonts = Validate.record({ body = font, heading = font }),
			panelTransparency = share,
			cornerRadius = pixels,
			padding = pixels,
			rimThickness = pixels,
			textStrokeThickness = pixels,
			textSizeMin = pixels,
			textSizeMax = pixels,
			textSizeBig = pixels,
		}),
		guide = Validate.record({
			color = color,
			beamWidth = Validate.number({ min = 0.05, max = 5 }),
			beamTransparency = share,
		}),
		scenery = Validate.record({
			groundSize = Validate.number({ min = 1, max = 2048 }),
			terrainLift = small,
			terrainDepth = small,
			terrainMargin = small,
			groundLift = small,
			pavingThickness = small,
			plazaRadius = studs,
			pathWidth = studs,
			lampsPerPath = Validate.number({ integer = true, min = 0, max = 20 }),
			lampHeight = studs,
			lampRange = Validate.number({ min = 0, max = 60 }),
			lampBrightness = Validate.number({ min = 0, max = 10 }),
			lampSize = small,
			seed = Validate.number({ integer = true, min = 0, max = 4294967295 }),
			trees = count,
			rocks = count,
			innerRadius = studs,
			outerRadius = studs,
			clearance = Validate.number({ min = 0, max = 100 }),
			treeHeight = range,
			rockSize = range,
		}),
	}),
	-- ADR 0009: cash stays under 1e15 per rebirth cycle.
	Economy = Validate.record({
		maxCash = Validate.number({ min = 1, max = 1e15 }),
		devCashGift = Validate.number({ min = 1, max = 1e15 }),
		levels = Validate.record({
			maxLevel = Validate.number({ integer = true, min = 1, max = 100 }),
			priceGrowth = Validate.number({ min = 1, max = 10 }),
		}),
		golden = Validate.record({
			every = Validate.number({ integer = true, min = 2, max = 10000 }),
			multiplier = Validate.number({ min = 1, max = 1000 }),
		}),
		rebirth = Validate.record({
			unlockCash = Validate.number({ min = 1, max = 1e15 }),
			pointScale = Validate.number({ min = 0.01, max = 1e6 }),
			pointUnit = Validate.number({ min = 1, max = 1e15 }),
			firstMinutes = Validate.record({
				min = Validate.number({ min = 0, max = 10000 }),
				max = Validate.number({ min = 1, max = 10000 }),
			}),
			cycles = Validate.number({ integer = true, min = 1, max = 100 }),
		}),
		offline = Validate.record({
			capHours = Validate.number({ min = 0.1, max = 168 }),
			rate = Validate.number({ min = 0, max = 1 }),
			minSeconds = Validate.number({ min = 0, max = 86400 }),
			stampSeconds = Validate.number({ min = 1, max = 600 }),
			devAwaySeconds = Validate.number({ min = 1, max = 604800 }),
		}),
		pacing = Validate.record({
			maxWaitSeconds = Validate.number({ min = 1, max = 86400 }),
			minAverageWaitSeconds = Validate.number({ min = 0, max = 86400 }),
			minTotalMinutes = Validate.number({ min = 0, max = 10000 }),
			maxTotalMinutes = Validate.number({ min = 1, max = 10000 }),
		}),
	}),
	Bonus = Validate.record({
		drops = Validate.record({
			minSeconds = Validate.number({ min = 1, max = 3600 }),
			maxSeconds = Validate.number({ min = 1, max = 3600 }),
			worthSeconds = Validate.number({ min = 0, max = 3600 }),
			minCash = Validate.number({ min = 0, max = 1e15 }),
			lifeSeconds = Validate.number({ min = 1, max = 3600 }),
			size = Validate.number({ min = 0.5, max = 20 }),
			height = Validate.number({ min = 0, max = 50 }),
			reach = Validate.number({ min = 1, max = 50 }),
			inset = Validate.number({ min = 0, max = 100 }),
		}),
		boost = Validate.record({
			clicks = Validate.number({ integer = true, min = 1, max = 1000 }),
			multiplier = Validate.number({ min = 1, max = 100 }),
			seconds = Validate.number({ min = 1, max = 3600 }),
			cooldownSeconds = Validate.number({ min = 0, max = 3600 }),
		}),
		parkour = Validate.record({
			centre = point,
			count = Validate.number({ integer = true, min = 2, max = 200 }),
			radius = Validate.number({ min = 0, max = 200 }),
			angleStep = Validate.number({ min = 1, max = 180 }),
			firstHeight = Validate.number({ min = 0, max = 100 }),
			rise = Validate.number({ min = 0, max = 20 }),
			platformSize = Validate.number({ min = 1, max = 50 }),
			platformThickness = Validate.number({ min = 0.2, max = 10 }),
			finishSize = Validate.number({ min = 1, max = 50 }),
			reach = Validate.number({ min = 1, max = 50 }),
			worthSeconds = Validate.number({ min = 0, max = 86400 }),
			minCash = Validate.number({ min = 0, max = 1e15 }),
			cooldownSeconds = Validate.number({ min = 1, max = 86400 }),
			minSeconds = Validate.number({ min = 0, max = 3600 }),
			timerMaxSeconds = Validate.number({ min = 10, max = 86400 }),
		}),
	}),
	Engagement = Validate.record({
		shownGoals = Validate.number({ integer = true, min = 1, max = 10 }),
		goals = Validate.list(Validate.record({
			id = Validate.string({ pattern = "^%u%w*$", hint = "like FirstLevel (PascalCase)", maxLength = 40 }),
			kind = Validate.string({ oneOf = { "machines", "levels", "income", "cash", "parkour" } }),
			target = Validate.number({ min = 1, max = 1e15 }),
			reward = reward,
		})),
		goalChecksPerSecond = Validate.number({ min = 0.1, max = 10 }),
		daily = Validate.record({
			rewards = Validate.list(reward),
			delaySeconds = Validate.number({ min = 0, max = 600 }),
		}),
		leaderboard = Validate.record({
			centre = point,
			width = studs,
			height = studs,
			lift = Validate.number({ min = 0, max = 100 }),
			rows = Validate.number({ integer = true, min = 1, max = 50 }),
			updateSeconds = Validate.number({ min = 0.5, max = 60 }),
		}),
		effects = Validate.record({
			particles = Validate.number({ integer = true, min = 0, max = 500 }),
			particleColor = color,
			shakeStuds = Validate.number({ min = 0, max = 5 }),
			shakeSeconds = Validate.number({ min = 0, max = 5 }),
			popSeconds = Validate.number({ min = 0.2, max = 60 }),
			popRise = Validate.number({ min = 0, max = 50 }),
		}),
		tutorial = Validate.record({
			steps = Validate.list(Validate.record({
				id = Validate.string({ pattern = "^%u%w*$", hint = "like FirstDropper (PascalCase)", maxLength = 40 }),
				kind = Validate.string({ oneOf = Tutorial.KINDS }),
				buildable = Validate.string({ pattern = "^%u%w*$", hint = "a buildable ID", maxLength = 40 }),
				level = Validate.optional(Validate.number({ integer = true, min = 2, max = 1000 })),
			})),
			checksPerSecond = Validate.number({ min = 0.5, max = 20 }),
			finishSeconds = Validate.number({ min = 0, max = 60 }),
		}),
	}),
	Assets = Validate.record({
		Sounds = Validate.map(assetKey, sound),
		Music = Validate.map(assetKey, sound),
	}),
	Audio = Validate.record({
		master = share,
		groups = Validate.map(Validate.string({ pattern = "^%u%w*$", hint = "like SFX (PascalCase)" }), share),
		sounds = Validate.map(
			Validate.string({ pattern = "^%u%w*$", hint = "like OreDrop (PascalCase)", maxLength = 40 }),
			Validate.record({
				asset = assetKey,
				group = Validate.string({ pattern = "^%u%w*$", hint = "a group in Audio.groups" }),
				volume = Validate.number({ min = 0, max = 10 }),
				speed = Validate.number({ min = 0.1, max = 4 }),
				jitter = Validate.number({ min = 0, max = 0.5 }),
				gap = Validate.number({ min = 0, max = 60 }),
				playing = Validate.number({ integer = true, min = 1, max = 16 }),
				range = Validate.optional(Validate.number({ min = 5, max = 2000 })),
			})
		),
		music = Validate.map(
			Validate.string({ pattern = "^%u%w*$", hint = "like Tier1 (PascalCase)", maxLength = 40 }),
			Validate.record({ asset = assetKey, volume = Validate.number({ min = 0, max = 10 }) })
		),
		startMusic = Validate.string({ pattern = "^%u%w*$", hint = "a track in Audio.music" }),
		dropChecksPerSecond = Validate.number({ min = 1, max = 60 }),
	}),
	-- UI sizes stay inside what a save may hold (`Logic/Settings.rule`).
	Settings = Validate.record({
		volumeStep = Validate.number({ integer = true, min = 1, max = 50 }),
		uiScales = Validate.list(Validate.number({ integer = true, min = 50, max = 200 })),
		screenRoom = Validate.number({ min = 0.5, max = 1 }),
		saveSeconds = Validate.number({ min = 1, max = 30 }),
	}),
	Strings = Validate.map(
		Validate.string({ pattern = "^%u%w*$", hint = "like Net (PascalCase)" }),
		Validate.map(
			Validate.string({ pattern = "^%l%w*$", hint = "like kicked (camelCase)" }),
			Validate.string({ pattern = "%S", hint = "like real words (not empty)", maxLength = 500 })
		)
	),
	-- Each entry's params are checked by its kind's own rule, after these pass.
	Buildables = Validate.registry(Validate.record({
		id = Validate.string({ pattern = "^%u%w*$", hint = "like CoalDropper (PascalCase)", maxLength = 40 }),
		kind = Validate.string({ oneOf = KIND_NAMES }),
		tier = Validate.number({ integer = true, min = 1, max = 20 }),
		price = Validate.number({ min = 0, max = 1e15 }),
		requires = Validate.list(Validate.string({ pattern = "^%u%w*$", hint = "a buildable ID" })),
		line = Validate.string({ oneOf = { "Main" } }),
		params = Validate.map(Validate.string({ pattern = "^%l%w*$", hint = "like itemValue" }), Validate.number()),
		pad = Validate.optional(point),
		levelPrice = Validate.optional(Validate.number({ min = 0, max = 1e15 })),
	})),
	-- Each perk's levels, costs and requirement are checked across fields by `Perks.problems`, after these pass.
	Perks = Validate.registry(Validate.record({
		id = Validate.string({ pattern = "^%u%w*$", hint = "like IncomeBoost (PascalCase)", maxLength = 40 }),
		order = Validate.number({ integer = true, min = 1, max = 1000 }),
		effect = Validate.string({ oneOf = Perks.EFFECTS :: { string } }),
		values = Validate.list(Validate.number({ min = 0.01, max = 1e15 })),
		costs = Validate.list(Validate.number({ integer = true, min = 1, max = 1e9 })),
		requires = Validate.optional(Validate.record({
			perk = Validate.string({ pattern = "^%u%w*$", hint = "a perk ID", maxLength = 40 }),
			level = Validate.number({ integer = true, min = 1, max = 100 }),
		})),
	})),
})

local Schema = {}

--[[
	Checks every config source.
	@param sources the raw config tables, as `Config/Sources.luau` returns them
	@return one line per problem, such as `Tuning.Timing.simRate: must be at least 1, got 0`; empty when valid
]]
function Schema.validate(sources: any): { string }
	local problems = Validate.run(sources, rules, "")
	-- Rules across several fields run only on fields that passed, so each problem is reported once.
	if #problems == 0 then
		for _, problem in PlotLayout.problems(sources.Plots) do
			table.insert(problems, problem)
		end
		local ids = Purchase.sortedIds(sources.Buildables)
		for _, problem in Schema.buildableProblems(sources, ids) do
			table.insert(problems, problem)
		end
		for _, problem in FactoryLayout.problems(sources.Factory, sources.Plots, sources.Buildables, ids) do
			table.insert(problems, problem)
		end
		for _, problem in Perks.problems(sources.Perks, sources.Strings.Perks) do
			table.insert(problems, problem)
		end
		local rebirth = sources.Economy.rebirth
		if rebirth.firstMinutes.min > rebirth.firstMinutes.max then
			table.insert(problems, "Economy.rebirth.firstMinutes: min is more than max")
		end
		for _, problem in ParkourLayout.problems(sources.Bonus, sources.Plots) do
			table.insert(problems, problem)
		end
		for _, problem in PlotArt.problems(sources.Art, sources.Plots) do
			table.insert(problems, problem)
		end
		for _, problem in Scenery.problems(sources.Art) do
			table.insert(problems, problem)
		end
		for _, problem in PropArt.problems(sources.Art, sources.Factory) do
			table.insert(problems, problem)
		end
		for _, problem in TowerArt.problems(sources.Bonus.parkour, sources.Art) do
			table.insert(problems, problem)
		end
		for _, problem in Tutorial.problems(sources.Engagement.tutorial, sources.Buildables, sources.Strings.Tutorial) do
			table.insert(problems, problem)
		end
		for _, problem in Schema.audioProblems(sources.Audio, sources.Assets) do
			table.insert(problems, problem)
		end
		for _, problem in Schema.settingsProblems(sources.Settings, sources.Audio) do
			table.insert(problems, problem)
		end
		-- The theme must colour every machine and nothing that is not one.
		for _, id in ids do
			if sources.Art.accents[id] == nil then
				table.insert(problems, `Art.accents.{id}: missing; every machine needs a colour`)
			end
		end
		for id in sources.Art.accents do
			if sources.Buildables[id] == nil then
				table.insert(problems, `Art.accents.{id}: "{id}" is not a buildable`)
			end
		end
	end
	return problems
end

--[[
	Checks what spans buildable files: each kind's params, levels only on kinds that have them, requirements that
	exist and never loop, and a name in `Strings.Buildables` for every machine.
	@param sources the raw config tables, already passing the per-field rules
	@param ids every buildable ID, sorted
	@return one line per problem
]]
function Schema.buildableProblems(sources: any, ids: { string }): { string }
	local problems: { string } = {}
	local buildables = sources.Buildables
	local names = sources.Strings.Buildables or {}
	for _, id in ids do
		local def = buildables[id]
		local kind = (Kinds :: { [string]: KindTypes.Kind })[def.kind]
		for _, problem in Validate.run(def.params, kind.params, `Buildables.{id}.params`) do
			table.insert(problems, problem)
		end
		if def.levelPrice ~= nil and not kind.levels then
			table.insert(problems, `Buildables.{id}.levelPrice: a {def.kind} has no levels; remove it`)
		end
		for _, required in def.requires do
			if buildables[required] == nil then
				table.insert(problems, `Buildables.{id}.requires: "{required}" is not a buildable`)
			end
		end
		local key = string.lower(string.sub(id, 1, 1)) .. string.sub(id, 2)
		if names[key] == nil then
			table.insert(problems, `Strings.Buildables.{key}: missing; every machine needs a name`)
		end
	end
	-- A loop of requirements would hide every pad in it forever. Walk each chain; a chain longer than the registry
	-- must revisit a machine.
	for _, id in ids do
		local seen: { [string]: boolean } = {}
		local stack = { id }
		local looped = false
		while #stack > 0 and not looped do
			local current = table.remove(stack) :: string
			local def = buildables[current]
			if def then
				for _, required in def.requires do
					if required == id then
						looped = true
					elseif not seen[required] then
						seen[required] = true
						table.insert(stack, required)
					end
				end
			end
		end
		if looped then
			table.insert(problems, `Buildables.{id}.requires: the requirements loop back to {id}`)
		end
	end
	return problems
end

--[[
	Checks that every sound and track names an asset that exists and a group that exists, and that the starting track
	is a track (ADR 0032).
	@param audio the `Audio` config, already passing the per-field rules
	@param assets the `Assets` config, the same
	@return one line per problem
]]
function Schema.audioProblems(audio: any, assets: any): { string }
	local problems: { string } = {}
	local names: { string } = {}
	for name in audio.sounds do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local row = audio.sounds[name]
		if assets.Sounds[row.asset] == nil then
			table.insert(problems, `Audio.sounds.{name}.asset: "{row.asset}" is not in Assets.Sounds`)
		end
		if audio.groups[row.group] == nil then
			table.insert(problems, `Audio.sounds.{name}.group: "{row.group}" is not in Audio.groups`)
		end
	end
	local tracks: { string } = {}
	for name in audio.music do
		table.insert(tracks, name)
	end
	table.sort(tracks)
	for _, name in tracks do
		local row = audio.music[name]
		if assets.Music[row.asset] == nil then
			table.insert(problems, `Audio.music.{name}.asset: "{row.asset}" is not in Assets.Music`)
		end
	end
	if audio.groups.Music == nil then
		table.insert(problems, "Audio.groups.Music: missing; music plays in this group")
	end
	if audio.music[audio.startMusic] == nil then
		table.insert(problems, `Audio.startMusic: "{audio.startMusic}" is not in Audio.music`)
	end
	return problems
end

--[[
	Turns a list of problems into one readable message for an error or the terminal.
	@param problems the lines from `Schema.validate`
	@return a message with a heading and one indented line per problem
]]
function Schema.report(problems: { string }): string
	local noun = if #problems == 1 then "problem" else "problems"
	return `Config has {#problems} {noun}. Fix these in src/shared/Config:\n  ` .. table.concat(problems, "\n  ")
end

--[[
	Checks the settings screen against what it sets: UI sizes go smallest first and include the normal size, and every
	volume slider has its sound group.
	@param settings the `Settings` config, already passing the per-field rules
	@param audio the `Audio` config, for its groups
	@return one line per problem
]]
function Schema.settingsProblems(settings: any, audio: any): { string }
	local problems: { string } = {}
	local scales: { number } = settings.uiScales
	if #scales == 0 then
		table.insert(problems, "Settings.uiScales: empty; offer at least the normal size, 100")
	end
	local normal = false
	for index, scale in scales do
		normal = normal or scale == 100
		if index > 1 and scale <= scales[index - 1] then
			table.insert(problems, `Settings.uiScales[{index}]: must be bigger than the size before it`)
		end
	end
	if #scales > 0 and not normal then
		table.insert(problems, "Settings.uiScales: must include the normal size, 100")
	end
	for _, slider in Settings.VOLUMES do
		if slider.group ~= "Master" and audio.groups[slider.group] == nil then
			table.insert(problems, `Audio.groups.{slider.group}: missing; the settings screen has a slider for it`)
		end
	end
	return problems
end

return Schema
