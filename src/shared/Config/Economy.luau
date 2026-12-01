--!strict
-- Economy: cash rules (plan section 5.1, ADR 0009) and rebirth (ADR 0010, ADR 0028). Offline earnings join in Phase 2.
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
	levels = {
		maxLevel = 10,
		priceGrowth = 1.6,
	},
	-- Golden items (ADR 0025): in every run of `every` items from one dropper, one is golden and worth `multiplier`
	-- times as much. A free surprise on the belt; on average it adds (multiplier - 1) / every to income, here 36%.
	golden = {
		every = 25,
		multiplier = 10,
	},
	-- Rebirth (ADR 0010, ADR 0028): Claude's recommendations, accepted by Daniel, with the unlock moved earlier at his
	-- request. A rebirth is allowed once this cycle has earned `unlockCash`. Income grows fast once tier 1 is complete,
	-- so this lands the first rebirth a couple of minutes after the last machine: 16.5 minutes in the balance tool.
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
	-- Pacing targets the balance tool checks on every run of the check (plan section 5.2, ADR 0022). Starting values.
	pacing = {
		-- No purchase, machine or level, should take longer than this to save up for. The first fun gate found waits of
		-- over two minutes too long (ADR 0023).
		maxWaitSeconds = 40,
		-- Buying all of tier 1 should fill most of a 20-minute first session, without dragging past it.
		minTotalMinutes = 12,
		maxTotalMinutes = 25,
	},
}

return Economy
