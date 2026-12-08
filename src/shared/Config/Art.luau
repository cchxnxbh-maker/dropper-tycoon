--!strict
-- Art: how the world, the plots and the machines look (Phase 2 art pass, ADR 0027). The theme is an ore and gem
-- foundry (ADR 0026): dark steel machines with a glowing band in each machine's own colour (`accents`), rubber belts
-- between hazard-yellow rails, brick furnaces full of lava, on concrete plots in a grassy valley ringed by green hills
-- under snowy mountains and a cloudy sky.
-- Every model is built by code from these numbers (`Logic/MachineArt.luau`, `Logic/Scenery.luau`), and the UI takes
-- its colours and fonts from `ui`. This file is the theme: nothing here changes how the game plays, and no gameplay
-- file holds a look, so a new theme is a new copy of this file plus new model code (ADR 0027). Distances are in studs. Colours are hex strings so the file stays plain data that Lune can read.
-- Ranges are checked by `Config/Schema.luau`. Read it through `Config`, which validates and freezes it.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local Config = require("../Config")
--     local steel = Config.Art.colors.steel

local Types = require("../Types/Config")

local Art: Types.Art = {
	colors = {
		-- The conveyor's frame and the dark parts of machines.
		frame = "#33373D",
		-- The rubber belt the items ride on.
		belt = "#1F2124",
		-- Posts, arms and hoppers.
		steel = "#6E7681",
		-- The collector's furnace.
		brick = "#8A4E3B",
		-- The yellow of the hazard stripes round each plot's floor (the seams between its plates show `plot.slab`).
		trim = "#E8B023",
		-- The valley the plots stand in.
		ground = "#5A8A3C",
		plaza = "#A8A196",
		path = "#9A8B74",
		trunk = "#6B4A2F",
		-- Trees and rocks pick one of these each, so the valley never looks copied and pasted.
		leaves = { "#4E8A3A", "#3F7A33", "#66A04A" },
		rock = { "#7D7A76", "#696661", "#8F8A84" },
		lamp = "#FFD18A",
	},
	-- Colours that tell the player something, drawn by their client (moved here from gameplay config in art pass 2,
	-- ADR 0034). A theme may change them, but each should still read at a glance: go, locked, look here, rare.
	signals = {
		-- A purchase pad the player can pay for, and one they cannot pay for yet.
		pad = "#4CAF50",
		padLocked = "#6B6F73",
		-- The arrow over the cheapest pad the player can pay for now.
		arrow = "#39E75F",
		-- A golden item on the belt, worth many plain ones (ADR 0025).
		golden = "#FFC83D",
		-- An item whose dropper has no accent colour.
		item = "#E8D9A8",
	},
	-- The colour a machine is drawn in when `accents` has none for it. The check fails on a missing accent, so these
	-- show only while a new machine is being added.
	fallbacks = {
		conveyor = "#3A3F44",
		collector = "#2E6E9E",
		dropper = "#9A9EA3",
		upgrader = "#C8873A",
	},
	-- Each machine's own colour, by its ID: a dropper's ore, an upgrader's glow, a conveyor's rails, a collector's lava.
	-- The check fails when a machine has none, so a new machine is one buildable file plus one line here.
	accents = {
		BasicCollector = "#FF7A1A",
		BigCollector = "#FF4D2E",
		CoalDropper = "#3A3A3A",
		CopperDropper = "#D9773A",
		Crystallizer = "#64FFDA",
		DiamondDropper = "#8FF3FF",
		EmeraldDropper = "#2ECC71",
		Engraver = "#BA68C8",
		FastConveyor = "#3FA7F5",
		GoldDropper = "#F2C230",
		IronDropper = "#A86F55",
		MegaCollector = "#B04DFF",
		Painter = "#F06292",
		Plater = "#FFD54F",
		Polisher = "#FFF59D",
		RubyDropper = "#E0245E",
		SapphireDropper = "#2F6FE0",
		SilverDropper = "#DDE4EA",
		Smelter = "#FF8A3D",
		Sorter = "#9CCC65",
		StarterConveyor = "#E8B023",
		TinDropper = "#B8C2C8",
		TurboConveyor = "#E2475A",
		Washer = "#4FC3F7",
	},
	conveyor = {
		-- The rubber's thickness on top of the frame.
		beltThickness = 0.3,
		-- The rails along both edges of the belt: how thick, and how far they rise above the belt.
		railThickness = 0.3,
		railRise = 0.5,
	},
	dropper = {
		-- The glowing band round the hopper's middle, in the dropper's colour.
		bandHeight = 0.5,
		-- The nozzle under the hopper, as a share of the hopper's width, and its length.
		nozzleScale = 0.5,
		nozzleLength = 1,
		-- The lump of ore on the hopper's lid, as a share of the hopper's width.
		oreScale = 0.6,
	},
	upgrader = {
		-- The glowing curtain that items pass through, in the upgrader's colour.
		beamThickness = 0.2,
		beamTransparency = 0.35,
		-- The feet under each post.
		footSize = 1.6,
		footHeight = 0.4,
		lightRange = 10,
		lightBrightness = 1.5,
	},
	collector = {
		-- The steel rim round the furnace mouth: its thickness and how far it stands above the lava.
		rimThickness = 0.4,
		rimRise = 0.5,
		chimneyWidth = 1.6,
		chimneyHeight = 8,
		lightRange = 14,
		lightBrightness = 2,
	},
	-- Each plot's floor (`Logic/PlotArt`): a factory floor of steel tread plates in a checker of two greys, with dark
	-- seams between them, inside a band of yellow and black hazard stripes, with a striped bollard at each corner.
	plot = {
		-- Width of the hazard band round the plot's edge, and the length of each stripe along it.
		trimWidth = 2.5,
		stripeLength = 4,
		hazardDark = "#202226",
		-- The plates: how many along each side, how thick, the seam between two, and their two colours.
		platesPerSide = 8,
		plateThickness = 0.2,
		plateGap = 0.4,
		plateColors = { "#646B73", "#575E66" },
		plateMaterial = "DiamondPlate",
		-- The bollards at the corners: how wide and how tall.
		bollardSize = 1.4,
		bollardHeight = 3,
		-- The slab under the plates, which shows in the seams; the spawn pad; and the sign's face.
		slab = "#2B2E33",
		spawn = "#E3C35A",
		sign = "#2F3B45",
	},
	-- The plot's sign stand (`Logic/PropArt`, ADR 0034): two steel posts on feet, a frame round the sign, a yellow
	-- cap along its top, and a lamp on each post.
	sign = {
		postWidth = 1.2,
		footSize = 2.4,
		footHeight = 0.6,
		frameWidth = 0.5,
		capHeight = 0.8,
		lampSize = 1.2,
		lightRange = 14,
		lightBrightness = 1.2,
	},
	-- Each purchase pad (`Logic/PropArt`, ADR 0034): a dark steel frame round the glowing pad, with yellow corner caps,
	-- and the floating sign over it: its size and lift in studs, and how far away it still shows.
	pads = {
		frameWidth = 0.5,
		frameRise = 0.2,
		cornerSize = 0.8,
		material = "Neon",
		lockedMaterial = "SmoothPlastic",
		labelWidth = 10,
		labelHeight = 3.6,
		labelLift = 3.5,
		labelDistance = 90,
	},
	-- A cash drop (ADR 0024): a gold coin standing on its edge, with a light, that the owner's client spins and bobs.
	coin = {
		color = "#FFD54A",
		material = "Neon",
		-- The coin's thickness; its width is `Bonus.drops.size`.
		thickness = 0.5,
		spinDegreesPerSecond = 150,
		bobStuds = 0.6,
		bobSeconds = 1.6,
		lightRange = 12,
		lightBrightness = 2,
		-- The colour of the symbol on both faces.
		symbolColor = "#8A5A00",
	},
	-- The parkour tower (`Logic/TowerArt`, ADR 0034): a brick chimney in the middle of the spiral with yellow steel
	-- bands and a glowing beacon on top, platforms in ore colours that climb from coal to diamond, a green start, and a
	-- gold finish with a glowing rim and a flag.
	tower = {
		-- Platforms take their colour by height: the lowest share of the climb the first colour, the top the last.
		platformColors = { "#4A4A4A", "#D9773A", "#B8C2C8", "#F2C230", "#2ECC71", "#2F6FE0", "#8FF3FF" },
		platformMaterial = "DiamondPlate",
		start = "#4CAF50",
		finish = "#E3C35A",
		finishMaterial = "Foil",
		-- The dark edge under each platform, this much wider on every side.
		edgeWidth = 0.3,
		edgeThickness = 0.4,
		-- The glowing rim round the finish.
		rimWidth = 0.6,
		rimHeight = 0.4,
		rimColor = "#FFE07A",
		-- The brick chimney in the middle: its radius, how far it rises above the finish's top, a yellow steel band
		-- every `bandEvery` studs, and the dark plinth at its foot.
		columnRadius = 6,
		columnOverhang = 12,
		bandEvery = 14,
		bandHeight = 1,
		bandWidth = 0.5,
		plinthHeight = 2,
		plinthWidth = 2,
		-- The glowing ball on top of the chimney, seen from every plot.
		beaconSize = 5,
		beaconColor = "#FFB23D",
		beaconRange = 40,
		beaconBrightness = 3,
		-- The flag on the finish's outer corner.
		flagHeight = 10,
		flagWidth = 4,
		flagDepth = 2.5,
		flagColor = "#E2475A",
	},
	-- The leaderboard's stand (`Logic/PropArt`, ADR 0034) and the table drawn on it (`Views/LeaderboardBoard`).
	board = {
		color = "#2F3B45",
		postWidth = 1.6,
		footSize = 3,
		footHeight = 0.8,
		frameWidth = 0.8,
		capHeight = 1.2,
		lampSize = 1.6,
		lightRange = 18,
		lightBrightness = 1.5,
		-- The table: the title, the header row's band, every other row's stripe, and the top three ranks.
		titleColor = "#FFD54A",
		headerColor = "#1F2730",
		stripeColor = "#3A4855",
		rankColors = { "#FFD54A", "#DDE4EA", "#D9773A" },
	},
	items = {
		-- The material of an item at each stage: raw ore, refined, polished. Roblox material names.
		materials = { "Slate", "Metal", "Foil" },
		-- An item is raw ore until it passes this many upgraders, then shiny metal, then polished after
		-- `polishedAfter`.
		refinedAfter = 1,
		polishedAfter = 3,
		-- How far an item turns as it travels, in degrees per stud, so the belt looks alive.
		spinPerStud = 12,
	},
	-- Flowers on the valley's grass (`Logic/Meadow`): clusters of small flowers on stems, from `spread.min` to `.max`
	-- from the middle of the map, kept clear of the plots, paths and plaza.
	meadow = {
		seed = 11,
		spread = { min = 70, max = 620 },
		flowerClusters = 70,
		flowersPerCluster = 5,
		clusterRadius = 2.5,
		flowerSize = 0.7,
		flowerHeight = 2,
		stemColor = "#3F7A2C",
		flowerColors = { "#FFFFFF", "#FFE066", "#FF9EC0", "#B8A2FF", "#FF8A4C" },
	},
	-- What lies beyond the valley (`Logic/Horizon`): green hills round its rim and snowy mountains on the
	-- horizon, so the view never ends in empty haze. All of it always streams in, so it shows from any plot.
	horizon = {
		seed = 7,
		-- Hills: domes of grass with their centres between `hillRadius.min` and `.max` from the middle of the map, this
		-- share of each one buried.
		hills = 40,
		hillSize = { min = 70, max = 160 },
		hillRadius = { min = 470, max = 600 },
		hillSink = 0.7,
		-- Mountains: rounded domes with a snow cap, between `mountainRadius.min` and `.max` from the middle.
		mountains = 22,
		mountainSize = { min = 180, max = 340 },
		mountainRadius = { min = 760, max = 940 },
		-- How tall a mountain is and how long along the range, as shares of its size (its depth across the range).
		mountainHeight = 0.65,
		mountainLength = { min = 1, max = 1.8 },
		-- The share of a mountain's height under snow.
		snowShare = 0.3,
		colors = {
			hill = { "#5E9440", "#4F8838", "#6AA14A" },
			mountain = { "#7A7470", "#6B6560", "#857D74" },
			snow = "#F4F7FA",
		},
	},
	-- The sky's clouds (Roblox's own Clouds, no images needed): how much of the sky they cover, how thick, what colour.
	sky = { cloudCover = 0.55, cloudDensity = 0.4, cloudColor = "#FFFFFF" },
	-- The look of every screen (`UI/Kit/Theme`): colours, fonts (Roblox font names) and sizes in pixels.
	ui = {
		colors = {
			panel = "#2A2422",
			-- The top of a panel's gradient, warmer than its bottom.
			panelTop = "#4A3A30",
			-- The rim round panels and buttons.
			rim = "#E8B023",
			text = "#FFF8EC",
			mutedText = "#D7C7B4",
			-- The dark outline round all text, so it reads over any background.
			textStroke = "#1A1210",
			cash = "#7CF06A",
			button = "#F2A12E",
			-- The bottom of a button's gradient.
			buttonBottom = "#D9761A",
			buttonText = "#FFFFFF",
			signText = "#FFFFFF",
			-- The settings screen's sliders (ADR 0033): the empty track and the part filled up to the value.
			sliderTrack = "#1A1210",
			sliderFill = "#E8B023",
		},
		fonts = { body = "GothamBold", heading = "FredokaOne" },
		panelTransparency = 0.08,
		cornerRadius = 12,
		padding = 10,
		rimThickness = 3,
		textStrokeThickness = 2,
		-- Text never shrinks below or grows beyond these, however big the screen.
		textSizeMin = 12,
		textSizeMax = 32,
		-- Headline text, such as the cash on the welcome-back screen, may grow up to this.
		textSizeBig = 72,
	},
	-- The new-player tutorial's guide (ADR 0030): a glowing line from the player to the next pad, and a bobbing arrow
	-- over that pad. Cyan, so it never reads as the green cheapest-pad arrow it replaces while the tutorial runs.
	guide = {
		color = "#3FD8FF",
		beamWidth = 0.7,
		beamTransparency = 0.2,
	},
	scenery = {
		-- The grass valley under everything. It covers the place's baseplate. The grass itself is Roblox terrain, whose
		-- blades sway (the place's Terrain.Decoration is on), over a plain slab that shows only where terrain has not
		-- streamed in. The terrain's top stands `terrainLift` above the slab's and it is `terrainDepth` thick; it is
		-- cleared from under the plots, paths and plaza with `terrainMargin` to spare, so no blade pokes through them.
		groundSize = 2048,
		terrainLift = 0.3,
		terrainDepth = 4,
		terrainMargin = 2,
		-- How far the valley's top stands above the baseplate's, so the two never flicker.
		groundLift = 0.05,
		-- Thickness of the plaza's paving; the paths are half as thick, so the plaza covers where they meet.
		pavingThickness = 0.3,
		-- The paved plaza in the middle, round the parkour tower and the leaderboard.
		plazaRadius = 64,
		-- The paths from the plaza to each plot's front edge.
		pathWidth = 12,
		-- Lamps along each path: how many, how tall, and how far they light.
		lampsPerPath = 2,
		lampHeight = 12,
		lampRange = 24,
		lampBrightness = 1.5,
		-- The lamp's glowing globe; its post is half as wide.
		lampSize = 1.6,
		-- Trees and rocks scattered between the plots and round the outside. The same seed gives the same valley.
		seed = 2026,
		trees = 48,
		rocks = 40,
		-- Where scattered things may stand, measured from the middle of the map.
		innerRadius = 90,
		outerRadius = 440,
		-- Nothing scattered stands closer than this to a plot's edge or a path.
		clearance = 10,
		treeHeight = { min = 10, max = 18 },
		rockSize = { min = 2, max = 6 },
	},
}

return Art
