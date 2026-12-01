--!strict
-- Prestige: when a rebirth is allowed and how many points it pays (ADR 0010, ADR 0028).
--
-- A rebirth is allowed once the current cycle has earned `Economy.rebirth.unlockCash`. Points come from all the cash
-- the player has ever earned: in all, floor(pointScale * sqrt(lifetime / pointUnit)). A rebirth pays the difference
-- from the points already awarded, times the Point Booster perk, rounded down. Because the square root grows more
-- slowly than the cash, many short cycles never pay more than one long cycle that earns the same cash.
--
-- Pure Luau. State owned: none.
--
-- Usage:
--     if Prestige.unlocked(earned, Config.Economy.rebirth) then
--         local gain = Prestige.gain(lifetime, awarded, effects.points, Config.Economy.rebirth)
--     end

local Types = require("../Types/Config")

local Prestige = {}

--[[
	@param earned cash earned in the current cycle
	@param rules `Economy.rebirth`
	@return true when a rebirth is allowed now
]]
function Prestige.unlocked(earned: number, rules: Types.Rebirth): boolean
	return earned >= rules.unlockCash
end

--[[
	How far the current cycle is towards unlocking a rebirth, for the HUD meter. Income grows about exponentially through
	a cycle, so a plain share would sit near 0 until the last minute; the share of the number's digits moves at a
	steadier pace.
	@param earned cash earned in the current cycle
	@param rules `Economy.rebirth`
	@return 0 to 1: log(1 + earned) / log(1 + unlockCash)
]]
function Prestige.progress(earned: number, rules: Types.Rebirth): number
	return math.clamp(math.log(1 + math.max(0, earned)) / math.log(1 + rules.unlockCash), 0, 1)
end

--[[
	Points that all the cash ever earned is worth, before any booster.
	@param lifetime cash earned since the first join, 0 or more
	@param rules `Economy.rebirth`
	@return a whole number of points, 0 or more
]]
function Prestige.totalPoints(lifetime: number, rules: Types.Rebirth): number
	return math.floor(rules.pointScale * math.sqrt(math.max(0, lifetime) / rules.pointUnit))
end

--[[
	What a rebirth now would pay.
	@param lifetime cash earned since the first join
	@param awarded points already awarded by earlier rebirths, before boosters
	@param booster the Point Booster multiplier, 1 or more
	@param rules `Economy.rebirth`
	@return the points to add to the player's unspent points, a whole number, 0 or more
]]
function Prestige.gain(lifetime: number, awarded: number, booster: number, rules: Types.Rebirth): number
	local base = math.max(0, Prestige.totalPoints(lifetime, rules) - awarded)
	-- A small allowance keeps 10 * 1.1 at 11, where floating point would give 10.999.
	return math.floor(base * booster + 1e-9) -- const: rounding allowance, not a tuning value
end

return Prestige
