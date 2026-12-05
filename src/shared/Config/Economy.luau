--!strict
-- Economy: cash rules (plan section 5.1, ADR 0009), rebirth (ADR 0010, ADR 0028) and offline earnings (ADR 0029).
-- Every number here is a starting value for the balance pass.
-- Ranges are checked by `Config/Schema.luau`. Read it through `Config`, which validates and freezes it.
--
-- State owned: none. Read-only data.
--
-- Usage:
--     local Config = require("../Config")
--     local cap = Config.Economy.maxCash

local Types = require("../Types/Config")

local Economy: Types.Economy = {
	-- Cash stops rising at this amount in one rebirth cycle (ADR 0009). The balance tool keeps real play far below it.
	maxCash = 1e15,
	-- Added by the dev panel's Give cash button, for testing purchases quickly.
	devCashGift = 100000,
	-- Machine levels (ADR 0023). A bought machine's pad sells its next level, up to `maxLevel`; each level costs
	-- `priceGrowth` times the one before. Level 2's price is the machine's own `levelPrice`.
	-- Three levels, each worth a lot and costing a lot (ADR 0031): ten cheap levels per machine meant a purchase every
	-- few seconds, so there was always something to buy and nothing to save up for. Five was still too many.
	levels = {
		maxLevel = 3,
		priceGrowth = 3,
	},
	-- Golden items (ADR 0025): in every run of `every` items from one dropper, one is golden and worth `multiplier`
	-- times as much. A free surprise on the belt; on average it adds (multiplier - 1) / every to income, here 36%.
	golden = {
		every = 25,
		multiplier = 10,
	},
	-- Rebirth (ADR 0010, ADR 0028): Claude's recommendations, accepted by Daniel, with the unlock moved earlier at his
	-- request. A rebirth is allowed once this cycle has earned `unlockCash`. Income grows fast once tier 1 is complete,
	-- so this lands the first rebirth a couple of minutes after the last machine: 17.5 minutes in the balance tool.
	-- Points in all are floor(pointScale * sqrt(lifetime cash / pointUnit)); the unit is a fifth of the unlock, so the
	-- first rebirth pays about 22 points, enough for two or three perk levels.
	rebirth = {
		unlockCash = 2000000000,
		pointScale = 10,
		pointUnit = 400000000,
		-- `lune run balance` fails when the first rebirth unlocks outside these minutes, or when any of `cycles` cycles
		-- in a row reaches `maxCash`.
		firstMinutes = { min = 15, max = 20 },
		cycles = 10,
	},
	-- Offline earnings (ADR 0009, ADR 0029): when a player comes back, their factory pays for the time they were away,
	-- up to `capHours`, at `rate` of its normal income. The Longer Offline and Better Offline Rate perks multiply both.
	-- Paid once, on joining, when the player was away at least `minSeconds`.
	offline = {
		capHours = 2,
		rate = 0.5,
		minSeconds = 60,
		-- How often a playing player's "last seen" time is saved, so a server crash costs at most this much away time.
		stampSeconds = 30,
		-- The dev panel's test button pays as if the player had been away this long, to show the screen without
		-- leaving. Longer than the cap, so the cap shows too.
		devAwaySeconds = 10800,
	},
	-- Pacing targets the balance tool checks on every run of the check (plan section 5.2, ADR 0022). Starting values.
	-- The simulated player is an active one: they take every cash drop and keep the boost going (ADR 0031).
	pacing = {
		-- No purchase, machine or level, should take longer than this to save up for. The first fun gate found waits of
		-- over two minutes too long (ADR 0023).
		maxWaitSeconds = 40,
		-- Purchases should come no faster than this on average, so the player saves up between them. Daniel's playtests
		-- of 2026-12-02 found something to buy at every moment, still so with a purchase every 8 seconds (ADR 0031).
		minAverageWaitSeconds = 14,
		-- Buying all of tier 1 should fill most of a 20-minute first session, without dragging past it.
		minTotalMinutes = 12,
		maxTotalMinutes = 25,
	},
}

return Economy
