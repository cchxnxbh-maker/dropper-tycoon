--!strict
-- Art: how the world, the plots and the machines look (Phase 2 art pass, ADR 0027). The theme is an ore and gem
-- foundry (ADR 0026): dark steel machines with a glowing band in each machine's own colour (its `accent`), rubber belts
-- between hazard-yellow rails, brick furnaces full of lava, on concrete plots in a grassy valley ringed by boulders.
-- Every model is built by code from these numbers (`Logic/MachineArt.luau`, `Logic/Scenery.luau`), so changing the look
-- is editing this file. Distances are in studs. Colours are hex strings so the file stays plain data that Lune can read.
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
		-- The yellow trim round each plot's concrete floor (the floor's own colour is `Plots.colors.base`).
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
	plot = {
		-- Width of the yellow trim round the plot's edge.
		trimWidth = 1,
	},
	items = {
		-- An item is raw ore until it passes this many upgraders, then shiny metal, then polished after
		-- `polishedAfter`.
		refinedAfter = 1,
		polishedAfter = 3,
		-- How far an item turns as it travels, in degrees per stud, so the belt looks alive.
		spinPerStud = 12,
	},
	scenery = {
		-- The grass valley under everything. It covers the place's baseplate.
		groundSize = 1000,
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
		-- Big boulders on the rim of the valley, framing the view.
		boulders = 28,
		-- Where scattered things may stand, measured from the middle of the map.
		innerRadius = 90,
		outerRadius = 440,
		rimRadius = 470,
		-- Nothing scattered stands closer than this to a plot's edge or a path.
		clearance = 10,
		treeHeight = { min = 10, max = 18 },
		rockSize = { min = 2, max = 6 },
		boulderSize = { min = 30, max = 60 },
	},
}

return Art
