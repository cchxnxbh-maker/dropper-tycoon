--!strict
-- Specs for SaveLoad and SaveSchema: every stored fixture migrates and validates, the migration chain is complete,
-- newer saves are refused, bad saves are reported, and the original save is never changed.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Fixtures = require("../../fixtures/saves")
local Migrations = require("../../../src/server/Migrations")
local SaveLoad = require("../../../src/shared/Logic/SaveLoad")
local SaveSchema = require("../../../src/shared/Logic/SaveSchema")
local Settings = require("../../../src/shared/Logic/Settings")

local CURRENT = SaveSchema.CURRENT_VERSION

local function fixtureName(version: number): string
	return string.format("v%03d", version)
end

-- A fake schema at version 3 that accepts any table carrying `steps`, so the runner can be tested on its own.
local fakeSchema: SaveLoad.Schema = {
	CURRENT_VERSION = 3,
	validate = function(data)
		return if type(data.steps) == "table" then {} else { "steps: missing" }
	end,
}

local function step(from: number): SaveLoad.Migration
	return {
		from = from,
		to = from + 1,
		migrate = function(data)
			data.steps = data.steps or {}
			table.insert(data.steps, from)
			return data
		end,
	}
end

local fakeChain: { [string]: SaveLoad.Migration } = { a = step(0), b = step(1), c = step(2) }

describe("Save fixtures", function()
	it("has a stored fixture for every version from 0 to the current one", function()
		for version = 0, CURRENT do
			expect(Fixtures[fixtureName(version)] ~= nil).toBe(true)
		end
	end)

	it("has no fixture newer than the current version", function()
		for name in Fixtures do
			local version = tonumber(string.sub(name, 2))
			expect(version ~= nil and version <= CURRENT).toBe(true)
		end
	end)

	it("migrates and validates every stored fixture", function()
		for version = 0, CURRENT do
			local result = SaveLoad.prepare(Fixtures[fixtureName(version)], Migrations, SaveSchema)
			expect(result.kind).toBe("ready")
			if result.kind == "ready" then
				expect(result.data.schemaVersion).toBe(CURRENT)
				expect(result.fromVersion).toBe(version)
				expect(#SaveSchema.validate(result.data)).toBe(0)
			end
		end
	end)

	it("turns a new player's empty save into a fresh one with zero counts", function()
		local result = SaveLoad.prepare({}, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data).toEqual({
				schemaVersion = CURRENT,
				meta = { joins = 0, firstJoin = 0, lastJoin = 0 },
				dev = { testCounter = 0 },
				economy = { cash = 0, earned = 0, lifetime = 0 },
				factory = { owned = {}, levels = {} },
				bonus = { parkourClaimedAt = 0, parkourBest = 0 },
				goals = { done = {} },
				daily = { lastDay = 0, streak = 0 },
				prestige = { points = 0, awarded = 0, rebirths = 0, perks = {} },
				offline = { lastSeen = 0 },
				tutorial = { done = false },
				settings = { master = 100, music = 100, sfx = 100, ui = 100, uiScale = 100, reducedEffects = false },
			})
		end
	end)

	it("keeps a version 2 save's values and starts it with no cash and no machines", function()
		local result = SaveLoad.prepare(Fixtures.v002, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data.meta).toEqual(Fixtures.v002.meta)
			expect(result.data.dev).toEqual(Fixtures.v002.dev)
			expect(result.data.economy).toEqual({ cash = 0, earned = 0, lifetime = 0 })
			expect(result.data.factory).toEqual({ owned = {}, levels = {} })
		end
	end)

	it("refuses negative cash, owned entries that are not true or false, and levels below 2", function()
		local data = table.clone(Fixtures.v010) :: any
		data.economy = { cash = -1, earned = 0, lifetime = 0 }
		data.factory = { owned = { CoalDropper = 1 }, levels = { CoalDropper = 1, CopperDropper = 2.5 } }
		expect(#SaveSchema.validate(data)).toBe(4)
	end)

	it("starts a version 3 save's machines at level 1 and keeps what they own", function()
		local result = SaveLoad.prepare(Fixtures.v003, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data.factory).toEqual({ owned = Fixtures.v003.factory.owned, levels = {} })
			expect(result.data.economy.cash).toBe(Fixtures.v003.economy.cash)
		end
	end)

	it("starts a version 4 save with the parkour reward never claimed", function()
		local result = SaveLoad.prepare(Fixtures.v004, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data.bonus).toEqual({ parkourClaimedAt = 0, parkourBest = 0 })
			expect(result.data.factory).toEqual(Fixtures.v004.factory)
		end
	end)

	it("starts a version 5 save with no goals done, no streak and no parkour time, keeping its claim", function()
		local result = SaveLoad.prepare(Fixtures.v005, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data.bonus).toEqual({
				parkourClaimedAt = Fixtures.v005.bonus.parkourClaimedAt,
				parkourBest = 0,
			})
			expect(result.data.goals).toEqual({ done = {} })
			expect(result.data.daily).toEqual({ lastDay = 0, streak = 0 })
			expect(result.data.economy.cash).toBe(Fixtures.v005.economy.cash)
		end
	end)

	it(
		"starts a version 6 save's cycle and lifetime earnings at its cash, with no points, rebirths or perks",
		function()
			local result = SaveLoad.prepare(Fixtures.v006, Migrations, SaveSchema)
			expect(result.kind).toBe("ready")
			if result.kind == "ready" then
				local cash = Fixtures.v006.economy.cash
				expect(result.data.economy).toEqual({ cash = cash, earned = cash, lifetime = cash })
				expect(result.data.prestige).toEqual({ points = 0, awarded = 0, rebirths = 0, perks = {} })
				expect(result.data.factory).toEqual(Fixtures.v006.factory)
				expect(result.data.goals).toEqual(Fixtures.v006.goals)
			end
		end
	)

	it("refuses negative earnings, part points and perk levels below 1", function()
		local data = table.clone(Fixtures.v010) :: any
		data.economy = { cash = 0, earned = -1, lifetime = 0 }
		data.prestige = { points = 1.5, awarded = 0, rebirths = 0, perks = { IncomeBoost = 0 } }
		expect(#SaveSchema.validate(data)).toBe(3)
	end)

	it("refuses a negative parkour time, a goal marked with a number and a part-day streak", function()
		local data = table.clone(Fixtures.v010) :: any
		data.bonus = { parkourClaimedAt = 0, parkourBest = -1 }
		data.goals = { done = { FirstLevel = 1 } }
		data.daily = { lastDay = 1, streak = 1.5 }
		expect(#SaveSchema.validate(data)).toBe(3)
	end)

	it("starts a version 7 save with no last-seen time, so its first return pays nothing", function()
		local result = SaveLoad.prepare(Fixtures.v007, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data.offline).toEqual({ lastSeen = 0 })
			expect(result.data.prestige).toEqual(Fixtures.v007.prestige)
			expect(result.data.economy).toEqual(Fixtures.v007.economy)
		end
	end)

	it("refuses a negative or part-second last-seen time", function()
		local data = table.clone(Fixtures.v010) :: any
		data.offline = { lastSeen = -5 }
		expect(#SaveSchema.validate(data)).toBe(1)
		data.offline = { lastSeen = 1.5 }
		expect(#SaveSchema.validate(data)).toBe(1)
	end)

	it(
		"marks the tutorial done for a version 8 player who already built or rebirthed, and not for one who did not",
		function()
			local result = SaveLoad.prepare(Fixtures.v008, Migrations, SaveSchema)
			expect(result.kind).toBe("ready")
			if result.kind == "ready" then
				expect(result.data.tutorial).toEqual({ done = true })
				expect(result.data.factory).toEqual(Fixtures.v008.factory)
			end
			local fresh = table.clone(Fixtures.v008) :: any
			fresh.factory = { owned = {}, levels = {} }
			fresh.prestige = { points = 0, awarded = 0, rebirths = 0, perks = {} }
			local started = SaveLoad.prepare(fresh, Migrations, SaveSchema)
			if started.kind == "ready" then
				expect(started.data.tutorial).toEqual({ done = false })
			end
			local reborn = table.clone(fresh) :: any
			reborn.prestige = { points = 3, awarded = 20, rebirths = 1, perks = {} }
			local after = SaveLoad.prepare(reborn, Migrations, SaveSchema)
			if after.kind == "ready" then
				expect(after.data.tutorial).toEqual({ done = true })
			end
		end
	)

	it("refuses a tutorial flag that is not true or false", function()
		local data = table.clone(Fixtures.v010) :: any
		data.tutorial = { done = 1 }
		expect(#SaveSchema.validate(data)).toBe(1)
	end)

	it("gives a version 9 save the default settings and keeps the rest", function()
		local result = SaveLoad.prepare(Fixtures.v009, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data.settings).toEqual(Settings.defaults())
			expect(result.data.tutorial).toEqual(Fixtures.v009.tutorial)
			expect(result.data.economy).toEqual(Fixtures.v009.economy)
		end
	end)

	it(
		"refuses volumes outside 0 to 100, part percentages, a UI size outside 50 to 200 and a non-boolean flag",
		function()
			local data = table.clone(Fixtures.v010) :: any
			data.settings = { master = 101, music = -1, sfx = 50.5, ui = 100, uiScale = 300, reducedEffects = 1 }
			expect(#SaveSchema.validate(data)).toBe(5)
			data.settings = { master = 100, music = 100, sfx = 100, ui = 100, uiScale = 100 }
			expect(#SaveSchema.validate(data)).toBe(1)
		end
	)

	it("keeps a version 1 save's values and starts its test counter at 0", function()
		local result = SaveLoad.prepare(Fixtures.v001, Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data.meta).toEqual(Fixtures.v001.meta)
			expect(result.data.dev).toEqual({ testCounter = 0 })
		end
	end)

	it("keeps a current save's values as they are", function()
		local result = SaveLoad.prepare(Fixtures[fixtureName(CURRENT)], Migrations, SaveSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data).toEqual(Fixtures[fixtureName(CURRENT)])
		end
	end)
end)

describe("Migration chain", function()
	it("is complete for the real migrations", function()
		expect(SaveLoad.checkChain(Migrations, CURRENT)).toEqual({})
	end)

	it("reports a missing step", function()
		local problems = SaveLoad.checkChain({ a = step(0), c = step(2) }, 3)
		expect(problems).toEqual({ "no migration from version 1 to 2" })
	end)

	it("reports a step that skips a version", function()
		local skip: SaveLoad.Migration = { from = 0, to = 2, migrate = step(0).migrate }
		local problems = SaveLoad.checkChain({ a = skip, b = step(1) }, 2)
		expect(problems[1]).toBe("a: must go up exactly one version, from 0 to 2")
	end)

	it("reports two migrations from the same version", function()
		local problems = SaveLoad.checkChain({ a = step(0), b = step(0) }, 1)
		expect(problems).toEqual({ "b: version 0 already has a migration, a" })
	end)

	it("reports a migration beyond the current version", function()
		local problems = SaveLoad.checkChain({ a = step(0), b = step(1) }, 1)
		expect(problems).toEqual({ "b: starts at version 1, outside 0 to 0" })
	end)
end)

describe("SaveLoad.prepare", function()
	it("runs every step in order and stamps the version after each", function()
		local result = SaveLoad.prepare({ schemaVersion = 1, steps = {} }, fakeChain, fakeSchema)
		expect(result.kind).toBe("ready")
		if result.kind == "ready" then
			expect(result.data).toEqual({ schemaVersion = 3, steps = { 1, 2 } })
			expect(result.fromVersion).toBe(1)
		end
	end)

	it("refuses a save from a newer build and says which version", function()
		local result = SaveLoad.prepare({ schemaVersion = 4 }, fakeChain, fakeSchema)
		expect(result).toEqual({ kind = "newer", version = 4 })
	end)

	it("never changes the save it was given", function()
		local raw = { schemaVersion = 1, steps = { 9 } }
		SaveLoad.prepare(raw, fakeChain, fakeSchema)
		expect(raw).toEqual({ schemaVersion = 1, steps = { 9 } })
	end)

	it("reports a save that fails validation", function()
		local result = SaveLoad.prepare({ schemaVersion = 1, meta = { joins = -1 } }, Migrations, SaveSchema)
		expect(result.kind).toBe("invalid")
		if result.kind == "invalid" then
			expect(result.problems).toEqual({
				"meta.firstJoin: must be a number, got nil",
				"meta.joins: must be at least 0, got -1",
				"meta.lastJoin: must be a number, got nil",
			})
		end
	end)

	it("reports an unknown field, so a typo in a migration is caught", function()
		local save = { schemaVersion = 1, meta = { joins = 0, firstJoin = 0, lastJoin = 0 }, cahs = 5 }
		local result = SaveLoad.prepare(save, Migrations, SaveSchema)
		expect(result.kind).toBe("invalid")
	end)

	it("reports a version that is not a whole number of 0 or more", function()
		for _, bad in { -1, 1.5, "1", true } :: { any } do
			expect(SaveLoad.prepare({ schemaVersion = bad }, fakeChain, fakeSchema).kind).toBe("invalid")
		end
	end)

	it("reports a save that is not a table", function()
		expect(SaveLoad.prepare("hello", fakeChain, fakeSchema).kind).toBe("invalid")
	end)

	it("reports a migration that throws, without throwing itself", function()
		local broken: SaveLoad.Migration = {
			from = 0,
			to = 1,
			migrate = function(_data)
				error("boom", 0)
			end,
		}
		local result = SaveLoad.prepare({}, { a = broken }, { CURRENT_VERSION = 1, validate = fakeSchema.validate })
		expect(result.kind).toBe("invalid")
		if result.kind == "invalid" then
			expect(result.problems).toEqual({ "migration from version 0 failed: boom" })
		end
	end)

	it("reports a gap in the chain instead of looping", function()
		local result = SaveLoad.prepare({}, { a = step(0) }, fakeSchema)
		expect(result).toEqual({ kind = "invalid", problems = { "no migration from version 1" } })
	end)
end)

describe("SaveLoad.deepCopy", function()
	it("copies nested tables so changing the copy leaves the original alone", function()
		local original = { a = { b = { 1, 2 } }, c = "x" }
		local copy = SaveLoad.deepCopy(original)
		copy.a.b[1] = 99
		expect(original.a.b[1]).toBe(1)
		expect(copy.c).toBe("x")
	end)
end)
