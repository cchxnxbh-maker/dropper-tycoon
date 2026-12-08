--!strict
-- Factory: where the production line sits on every plot, how big its machines are, and the colours of pads and items
-- (Phase 1). How machines look is `Config/Art.luau` (ADR 0027).
-- Positions are in studs from the plot's pivot, the centre of its top face. Negative z is towards the front edge,
-- where the spawn pad is. The line winds back and forth across the plot in three rows (ADR 0023), ending near the
-- front with the collector. Each dropper's and upgrader's pad sits beside the belt next to it, on the left as the
-- belt runs: the back two rows face each other across a wide gap that holds both rows of pads, and the front row's
-- pads face the spawn. Conveyors and collectors have pads of their own near the front.
-- Colours are hex strings so the file stays plain data that Lune can read.
-- Ranges and fit (everything on the plot, nothing overlapping) are checked by `Config/Schema.luau`.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local Config = require("../Config")
--     local height = Config.Factory.line.height

local Types = require("../Types/Config")

local Factory: Types.Factory = {
	line = {
		-- The conveyor's corners, in order. It runs straight from each to the next, along x or z. Droppers and upgraders
		-- say how far along it they sit; the collector sits just past the last corner. Three rows of 120 studs joined
		-- by two bends of 30 make 420 studs: the back row from 0 to 120, the middle from 150 to 270, the front from 300.
		-- The bends are wide enough for a row of pads on each side of the gap.
		path = {
			{ x = 60, z = 60 },
			{ x = -60, z = 60 },
			{ x = -60, z = 30 },
			{ x = 60, z = 30 },
			{ x = 60, z = 0 },
			{ x = -60, z = 0 },
		},
		-- Height of the belt's top above the plot.
		height = 3,
		-- Width of the belt.
		width = 4,
	},
	-- Side length of the collector, the bin at the end of the line that turns items into cash.
	collectorSize = 8,
	-- Side length of a dropper's box, and how far above the belt it hangs.
	dropperSize = 3,
	dropperLift = 5,
	-- Gap between the belt and the bar of an upgrader's arch.
	upgraderClearance = 4,
	-- Thickness of the posts that hold up droppers and upgraders.
	postSize = 1,
	-- Side length of one box item.
	itemSize = 1.2,
	-- Side length and thickness of a purchase pad.
	padSize = 6,
	padThickness = 0.4,
	padGap = 2,
	-- A character may stand this far beyond a pad's edge and still buy from it, to allow for lag (plan section 4.4).
	padReach = 8,
	-- Standing on a pad you cannot afford asks again after this many seconds, so it buys once the cash is there.
	-- On a pad that sells levels, staying on it keeps buying them at this pace.
	padRetrySeconds = 0.5,
	-- Box items one dropper may show at once. Draw-side only.
	maxItemsPerDropper = 40,
	-- Items on other players' plots (plan section 4.12, ADR 0035). A plot is drawn while the camera is within `range`
	-- studs of its base; past `itemCap` items across all visited plots, only every second or third item is drawn
	-- (at most `maxStride`). Draw-side only.
	visit = {
		range = 150,
		itemCap = 300,
		maxStride = 3,
	},
	colors = {
		conveyor = "#3A3F44",
		collector = "#2E6E9E",
		dropper = "#9A9EA3",
		upgrader = "#C8873A",
		item = "#E8D9A8",
		pad = "#4CAF50",
		padLocked = "#6B6F73",
		-- The arrow over the cheapest pad the player can pay for now.
		arrow = "#39E75F",
		-- A golden item on the belt (ADR 0025).
		golden = "#FFC83D",
	},
}

return Factory
