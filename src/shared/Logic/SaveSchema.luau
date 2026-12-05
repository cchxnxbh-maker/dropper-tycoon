--!strict
-- SaveSchema: the shape of saved player data at the current version, and the rule that checks it (plan sections 4.7
-- and 12.1, ADR 0019).
--
-- Every save carries `schemaVersion`. Data saved at an older version is brought up to `CURRENT_VERSION` by the
-- migrations in `server/Migrations` (see `SaveLoad`), then checked here before the player enters the game. Saves hold
-- IDs and counts, never prices or rates, so a rebalance never needs a migration.
--
-- Changing the shape means: raise `CURRENT_VERSION`, update `SaveData` and `rule`, add one migration file and one
-- fixture of the old version under `tests/fixtures/saves/`. Published migrations and fixtures are never edited.
--
-- Pure Luau: no Roblox APIs, so Lune tests it. Exploiters can read it; it holds no secrets.
--
-- State owned: none.
--
-- Usage:
--     local problems = SaveSchema.validate(data)
--     if #problems > 0 then ... end -- one line per problem, such as `meta.joins: must be a whole number, got 1.5`

local Settings = require("./Settings")
local Validate = require("./Validate")

-- Facts the game keeps about the player's sessions. Times are server Unix seconds; 0 means not set yet.
export type Meta = {
	-- Sessions started on any server, counting this one.
	joins: number,
	-- When the first session started.
	firstJoin: number,
	-- When the most recent session started.
	lastJoin: number,
}

-- Developer test values, changed only through the dev panel (`DevService` owns them). Version 2 adds the counter that
-- the Phase 0 exit test raises and checks after a rejoin.
export type Dev = {
	testCounter: number,
}

-- Cash, owned by `EconomyService`. Version 3 adds it. A number, not always whole, because upgraders multiply.
-- Version 7 adds `earned`, the cash earned in the current rebirth cycle, and `lifetime`, the cash earned since the first
-- join (ADR 0028). Both count what the player was paid, never what they spent or got back as a refund.
export type Economy = {
	cash: number,
	earned: number,
	lifetime: number,
}

-- The machines the player has bought, by ID, owned by `PurchaseService`. Version 3 adds it. IDs only, never prices.
-- Version 4 adds `levels`: the level of each owned machine raised above 1 (ADR 0023). A machine not listed is level 1.
export type Factory = {
	owned: { [string]: boolean },
	levels: { [string]: number },
}

-- Active bonuses (ADR 0024), owned by `ParkourService`. Version 5 adds it: when the parkour reward was last claimed,
-- in server Unix seconds, so a rejoin does not skip the wait. 0 means never. Version 6 adds `parkourBest`: the player's
-- fastest climb in seconds, timed by the server (ADR 0025). 0 means never finished.
export type Bonus = {
	parkourClaimedAt: number,
	parkourBest: number,
}

-- Goals the player has finished, by goal ID, owned by `GoalService` (ADR 0025). Version 6 adds it.
export type Goals = {
	done: { [string]: boolean },
}

-- The daily login streak, owned by `DailyService` (ADR 0025). Version 6 adds it. `lastDay` is the UTC day number
-- (Unix seconds divided by a day) the last daily reward was paid; 0 means never. `streak` counts days in a row.
export type Daily = {
	lastDay: number,
	streak: number,
}

-- Rebirth and perks, owned by `PrestigeService` (ADR 0010, ADR 0028). Version 7 adds it. `points` are unspent;
-- `awarded` counts every point paid by rebirths before boosters, so the next rebirth pays only the difference;
-- `perks` holds the level of each perk bought, by perk ID. A perk not listed is level 0.
export type Prestige = {
	points: number,
	awarded: number,
	rebirths: number,
	perks: { [string]: number },
}

-- Offline earnings, owned by `OfflineService` (ADR 0029). Version 8 adds it. `lastSeen` is when the player was last
-- seen playing, in server Unix seconds, saved every few seconds and when they leave. 0 means unknown: nothing is paid.
export type Offline = {
	lastSeen: number,
}

-- The new-player tutorial, owned by `TutorialService` (ADR 0030). Version 9 adds it. `done` is true once the player
-- finished or skipped it; which step they are on is worked out from the machines they own, so it is not saved. A
-- rebirth keeps it (ADR 0010).
export type Tutorial = {
	done: boolean,
}

-- The player's settings, owned by `SettingsService` (ADR 0033). Version 10 adds it. The shape and its rule live in
-- `Logic/Settings`, shared with the save request. A rebirth keeps it (plan section 2).
export type Settings = Settings.Settings

export type SaveData = {
	schemaVersion: number,
	meta: Meta,
	dev: Dev,
	economy: Economy,
	factory: Factory,
	bonus: Bonus,
	goals: Goals,
	daily: Daily,
	prestige: Prestige,
	offline: Offline,
	tutorial: Tutorial,
	settings: Settings,
}

local SaveSchema = {}

-- The version this build writes. A save with a higher number was written by a newer build and is refused.
SaveSchema.CURRENT_VERSION = 10 -- const: the schema version, raised by hand with each migration

local count = Validate.number({ integer = true, min = 0 })
local machineId = Validate.string({ pattern = "^%u%w*$", hint = "a buildable ID", maxLength = 40 }) -- const: same limit as buildable IDs in config

SaveSchema.rule = Validate.record({
	schemaVersion = Validate.number({
		integer = true,
		min = SaveSchema.CURRENT_VERSION,
		max = SaveSchema.CURRENT_VERSION,
	}),
	meta = Validate.record({
		joins = count,
		firstJoin = count,
		lastJoin = count,
	}),
	dev = Validate.record({
		testCounter = count,
	}),
	-- The cash cap (ADR 0009) is enforced by EconomyService; the save only refuses what can never be right.
	economy = Validate.record({
		cash = Validate.number({ min = 0 }),
		earned = Validate.number({ min = 0 }),
		lifetime = Validate.number({ min = 0 }),
	}),
	factory = Validate.record({
		owned = Validate.map(machineId, Validate.boolean()),
		-- The top level is a tuning value and may change, so the save only refuses what can never be right.
		levels = Validate.map(machineId, Validate.number({ integer = true, min = 2 })),
	}),
	bonus = Validate.record({
		parkourClaimedAt = count,
		parkourBest = Validate.number({ min = 0 }),
	}),
	goals = Validate.record({
		done = Validate.map(
			Validate.string({ pattern = "^%u%w*$", hint = "a goal ID", maxLength = 40 }), -- const: same limit as goal IDs in config
			Validate.boolean()
		),
	}),
	daily = Validate.record({
		lastDay = count,
		streak = count,
	}),
	prestige = Validate.record({
		points = count,
		awarded = count,
		rebirths = count,
		-- The top level is a tuning value and may change, so the save only refuses what can never be right.
		perks = Validate.map(
			Validate.string({ pattern = "^%u%w*$", hint = "a perk ID", maxLength = 40 }), -- const: same limit as perk IDs in config
			Validate.number({ integer = true, min = 1 })
		),
	}),
	offline = Validate.record({
		lastSeen = count,
	}),
	tutorial = Validate.record({
		done = Validate.boolean(),
	}),
	settings = Settings.rule,
})

--[[
	Checks data against the current schema. Unknown fields count as problems, so a typo in a migration is caught.
	@param data the data to check, usually just migrated
	@return one line per problem, empty when the data is valid
]]
function SaveSchema.validate(data: any): Validate.Problems
	return Validate.run(data, SaveSchema.rule, "")
end

return SaveSchema
