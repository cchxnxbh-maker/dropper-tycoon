--!strict
-- Perks: the rules of the perk shop and what owned perks do (ADR 0010, ADR 0028). PrestigeService asks these before it
-- spends points; the factory, the pads and the balance tool read `effects`; the client uses the same functions to draw
-- the shop.
--
-- A perk has levels, one per value in its file. The next level can be bought when the perk is known, below its top
-- level, the perk it requires has reached the level asked, and the player has the points. The checks run in that
-- order, so the reason given is the first that fails.
--
-- Pure Luau. State owned: none.
--
-- Usage:
--     local effects = Perks.effects(levels, Config.Perks)
--     local reason = Perks.check("IncomeBoost", levels, points, Config.Perks)

local Types = require("../Types/Config")

-- What every owned perk adds up to. Multipliers are 1 and `startCash` 0 with no perks.
export type Effects = {
	-- Factory income is multiplied by this.
	income: number,
	-- Dropper intervals are multiplied by this.
	dropperSpeed: number,
	-- Cash each new cycle starts with.
	startCash: number,
	-- Machine and level prices are multiplied by this.
	discount: number,
	-- Points from a rebirth are multiplied by this.
	points: number,
	-- The offline cap and the offline rate are multiplied by these (ADR 0029).
	offlineCap: number,
	offlineRate: number,
}

-- Why a perk purchase was refused. "notEnoughPoints" and "locked" can happen to an honest player who clicks fast; the
-- others mean the client asked for something it was never shown.
export type Reason = "unknown" | "maxLevel" | "locked" | "notEnoughPoints"

-- What a perk's shop row sells now.
export type Offer = { id: string, level: number, cost: number }

local Perks = {}

Perks.REASONS = table.freeze({ "unknown", "maxLevel", "locked", "notEnoughPoints" })
Perks.EFFECTS =
	table.freeze({ "income", "dropperSpeed", "startCash", "discount", "points", "offlineCap", "offlineRate" })

--[[
	@param levels saved perk levels by ID; a perk not listed is at level 0
	@param id the perk
	@return its level, 0 or more
]]
function Perks.level(levels: { [string]: number }, id: string): number
	return levels[id] or 0
end

--[[
	What every owned perk adds up to.
	@param levels saved perk levels by ID
	@param perks the perk registry
	@return the effects; a perk ID with no definition is ignored, and a level past the top counts as the top
]]
function Perks.effects(levels: { [string]: number }, perks: { [string]: Types.PerkDef }): Effects
	local effects: Effects = {
		income = 1,
		dropperSpeed = 1,
		startCash = 0,
		discount = 1,
		points = 1,
		offlineCap = 1,
		offlineRate = 1,
	}
	for _, id in Perks.sortedIds(perks) do
		local def = perks[id]
		local level = math.min(Perks.level(levels, id), #def.values)
		if level > 0 then
			local value = def.values[level]
			if def.effect == "startCash" then
				effects.startCash += value
			else
				local key = def.effect :: any
				local current = (effects :: any)[key] :: number
				(effects :: any)[key] = current * value
			end
		end
	end
	return effects
end

--[[
	A perk level's value as a player reads it in the shop: a multiplier for income, a percentage for dropper speed,
	discount and points, cash for start cash, and for the offline perks the hours or the rate the player gets.
	@param def the perk
	@param level the level, 1 to the top
	@param offline `Economy.offline`, the base the offline perks multiply; without it they show their multiplier
	@return the number for `{value}` in the perk's info line; income 2 stays 2, a dropper speed of 0.8 becomes 20
	(faster), a discount of 0.9 becomes 10 (lower), points of 1.2 become 20 (more), an offline cap of 2 on a 2-hour
	base becomes 4 (hours), an offline rate of 1.3 on a 0.5 base becomes 65 (percent)
]]
function Perks.shown(def: Types.PerkDef, level: number, offline: Types.Offline?): number
	local value = def.values[math.clamp(level, 1, #def.values)]
	local percent = 100 -- const: a share to a percentage
	local tenths = 10 -- const: hours are shown to one decimal place
	if offline and def.effect == "offlineCap" then
		return math.round(offline.capHours * value * tenths) / tenths
	elseif offline and def.effect == "offlineRate" then
		return math.round(math.min(1, offline.rate * value) * percent)
	elseif def.effect == "dropperSpeed" or def.effect == "discount" then
		return math.round((1 - value) * percent)
	elseif def.effect == "points" then
		return math.round((value - 1) * percent)
	end
	return value
end

--[[
	What a perk's shop row sells now.
	@param id the perk
	@param levels saved perk levels by ID
	@param perks the perk registry
	@return the next level and its cost; nil when the perk is unknown or at its top level
]]
function Perks.offer(id: string, levels: { [string]: number }, perks: { [string]: Types.PerkDef }): Offer?
	local def = perks[id]
	if def == nil then
		return nil
	end
	local level = Perks.level(levels, id)
	if level >= #def.values then
		return nil
	end
	return { id = id, level = level + 1, cost = def.costs[level + 1] }
end

--[[
	Whether the perk's requirement is met.
	@param def the perk
	@param levels saved perk levels by ID
	@return true when it requires nothing or the perk it requires has reached the level asked
]]
function Perks.unlocked(def: Types.PerkDef, levels: { [string]: number }): boolean
	local requires = def.requires
	return requires == nil or Perks.level(levels, requires.perk) >= requires.level
end

--[[
	Checks one perk purchase.
	@param id the perk, from the request
	@param levels saved perk levels by ID
	@param points unspent prestige points
	@param perks the perk registry
	@return nil when the purchase may go ahead; otherwise the first reason it may not
]]
function Perks.check(
	id: string,
	levels: { [string]: number },
	points: number,
	perks: { [string]: Types.PerkDef }
): Reason?
	local def = perks[id]
	if def == nil then
		return "unknown"
	end
	local offer = Perks.offer(id, levels, perks)
	if offer == nil then
		return "maxLevel"
	elseif not Perks.unlocked(def, levels) then
		return "locked"
	elseif points < offer.cost then
		return "notEnoughPoints"
	end
	return nil
end

--[[
	The perks in shop order.
	@param perks the perk registry
	@return every ID, by `order` and then by ID
]]
function Perks.shopOrder(perks: { [string]: Types.PerkDef }): { string }
	local ids = Perks.sortedIds(perks)
	table.sort(ids, function(a: string, b: string): boolean
		local orderA, orderB = perks[a].order, perks[b].order
		if orderA ~= orderB then
			return orderA < orderB
		end
		return a < b
	end)
	return ids
end

--[[
	The IDs of the registry, sorted, so code that walks it never depends on hash order.
	@param perks the perk registry
	@return every ID, sorted
]]
function Perks.sortedIds(perks: { [string]: Types.PerkDef }): { string }
	local ids: { string } = {}
	for id in perks do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

--[[
	Checks what spans perk files: values and costs of the same length, a requirement that exists and is reachable, and
	a name and an info line in `Strings.Perks` for every perk. Run by `Config/Schema.luau` after the per-field rules.
	@param perks the perk registry, already passing the per-field rules
	@param strings `Strings.Perks`, or nil when missing
	@return one line per problem
]]
function Perks.problems(perks: { [string]: Types.PerkDef }, strings: { [string]: string }?): { string }
	local problems: { string } = {}
	local names = strings or {}
	for _, id in Perks.sortedIds(perks) do
		local def = perks[id]
		if #def.values == 0 then
			table.insert(problems, `Perks.{id}.values: needs at least one level`)
		end
		if #def.costs ~= #def.values then
			table.insert(problems, `Perks.{id}.costs: has {#def.costs} entries, needs one per value ({#def.values})`)
		end
		local requires = def.requires
		if requires then
			local other = perks[requires.perk]
			if other == nil then
				table.insert(problems, `Perks.{id}.requires: "{requires.perk}" is not a perk`)
			elseif requires.perk == id then
				table.insert(problems, `Perks.{id}.requires: a perk cannot require itself`)
			elseif requires.level > #other.values then
				table.insert(problems, `Perks.{id}.requires: {requires.perk} has only {#other.values} levels`)
			end
		end
		local key = string.lower(string.sub(id, 1, 1)) .. string.sub(id, 2)
		if names[key] == nil then
			table.insert(problems, `Strings.Perks.{key}: missing; every perk needs a name`)
		end
		if names[key .. "Info"] == nil then
			table.insert(problems, `Strings.Perks.{key}Info: missing; every perk says what it does`)
		end
	end
	return problems
end

return Perks
