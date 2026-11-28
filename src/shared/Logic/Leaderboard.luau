--!strict
-- Leaderboard: the order of the board in the middle of the map (ADR 0025): highest income first, then fastest climb,
-- then name, so two servers with the same players show the same board.
--
-- Pure Luau. State owned: none.
--
-- Usage:
--     local rows = Leaderboard.rank(entries, Config.Engagement.leaderboard.rows)

export type Entry = { name: string, income: number, best: number }

local Leaderboard = {}

local function before(a: Entry, b: Entry): boolean
	if a.income ~= b.income then
		return a.income > b.income
	end
	-- A climb beats none, and a faster climb beats a slower one.
	local aBest = if a.best > 0 then a.best else math.huge
	local bBest = if b.best > 0 then b.best else math.huge
	if aBest ~= bBest then
		return aBest < bBest
	end
	return a.name < b.name
end

--[[
	@param entries one per player, in any order
	@param rows most rows to keep
	@return a new list, best first, at most `rows` long
]]
function Leaderboard.rank(entries: { Entry }, rows: number): { Entry }
	local sorted = table.clone(entries)
	table.sort(sorted, before)
	while #sorted > rows do
		table.remove(sorted)
	end
	return sorted
end

--[[
	Whether a climb beats the best so far.
	@param time the new climb in seconds
	@param best the best so far; 0 when none
	@return true when it is the new best
]]
function Leaderboard.isBetter(time: number, best: number): boolean
	return time > 0 and (best <= 0 or time < best)
end

return Leaderboard
