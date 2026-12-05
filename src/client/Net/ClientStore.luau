--!strict
-- ClientStore: the client's read-only copy of the player's state (plan section 3.4). Controllers read it and listen
-- for changes; only the network layer (`Net/StateSync.luau`) writes it, from what the server sends. Nothing here is
-- trusted by the server.
--
-- It holds ten entries: `cash` (from CashSync), `factory` (from FactoryState), `bonus` (from BonusState),
-- `parkour` (from ParkourState), `parkourTimer` (from ParkourTimer), `goals` (from GoalState), `leaderboard` (from
-- LeaderboardState), `prestige` (from PrestigeState), `tutorial` (from TutorialState) and `settings` (from SettingsState, once on join). Path-based patches for the
-- whole save arrive when more state needs mirroring (ADR 0021).
--
-- State owned: the latest copy of each entry.
--
-- Usage:
--     local cash = ClientStore.get("cash")
--     ClientStore.changed("cash", function(value) ... end)

export type Factory = {
	owned: { [string]: boolean },
	-- Levels above 1, by machine ID (ADR 0023).
	levels: { [string]: number },
	starts: { [string]: number },
	tick: number,
	serverTime: number,
	incomeRate: number,
	-- The perk effects the server sim runs with (ADR 0028).
	income: number,
	dropperSpeed: number,
}

-- The last cash the server sent, the cash earned this rebirth cycle and in all (ADR 0028), and the server time it was
-- sent at.
export type Cash = { cash: number, earned: number, lifetime: number, serverTime: number, tick: number }

-- Rebirths and perks, from PrestigeState (ADR 0028): unspent points, points awarded so far, rebirths, perk levels.
export type Prestige = { points: number, awarded: number, rebirths: number, perks: { [string]: number } }

-- The boost meter and boost, from BonusState (ADR 0024). `boostUntil` and `readyAt` (when the meter takes clicks again
-- after the cooldown, ADR 0031) are server times.
export type Bonus = { clicks: number, boost: number, boostUntil: number, readyAt: number }

-- When the parkour reward is ready, from ParkourState: a server time, 0 when ready now; and the player's best climb in
-- seconds, 0 when none.
export type Parkour = { readyAt: number, best: number }

-- The player's climb timer, from ParkourTimer (ADR 0025): the server time it started, 0 when stopped.
export type ParkourTimer = { startedAt: number }

-- The goals the player has done, from GoalState (ADR 0025).
export type Goals = { done: { [string]: boolean } }

-- The board in the middle of the map, from LeaderboardState (ADR 0025).
export type LeaderboardRow = { name: string, income: number, best: number }
export type Leaderboard = { rows: { LeaderboardRow }, recordName: string, recordTime: number }

-- The new-player tutorial, from TutorialState (ADR 0030): the step the player is on, from 1, and whether it is over.
export type Tutorial = { step: number, done: boolean }

-- The player's saved settings, from SettingsState (ADR 0033). SettingsController holds the live copy after that.
export type Settings = {
	master: number,
	music: number,
	sfx: number,
	ui: number,
	uiScale: number,
	reducedEffects: boolean,
}

export type Key =
	"cash"
	| "factory"
	| "bonus"
	| "parkour"
	| "parkourTimer"
	| "goals"
	| "leaderboard"
	| "prestige"
	| "tutorial"
	| "settings"

local ClientStore = {}

local values: { [string]: any } = {}
local listeners: { [string]: { (value: any) -> () } } = {}

--[[
	The latest value of an entry.
	@param key "cash" (a `Cash`), "factory" (a `Factory`), "bonus" (a `Bonus`), "parkour" (a `Parkour`),
	"parkourTimer" (a `ParkourTimer`), "goals" (a `Goals`), "leaderboard" (a `Leaderboard`), "prestige" (a
	`Prestige`), "tutorial" (a `Tutorial`) or "settings" (a `Settings`)
	@return the value; nil until the server has sent it
]]
function ClientStore.get(key: Key): any
	return values[key]
end

--[[
	Calls `listener` with each new value of an entry, and at once with the current one if there is one.
	@param key the entry
	@param listener called with the new value
	@return a function that stops the calls
]]
function ClientStore.changed(key: Key, listener: (value: any) -> ()): () -> ()
	local list = listeners[key]
	if list == nil then
		list = {}
		listeners[key] = list
	end
	table.insert(list, listener)
	if values[key] ~= nil then
		task.spawn(listener, values[key])
	end
	return function()
		local index = table.find(list, listener)
		if index then
			table.remove(list, index)
		end
	end
end

--[[
	Stores a new value and tells the listeners. Only `Net/StateSync.luau` calls this.
	@param key the entry
	@param value the new value, as the server sent it
]]
function ClientStore.write(key: Key, value: any)
	values[key] = value
	-- A copy, so a listener that stops itself does not skip the next one.
	local list: { (value: any) -> () } = table.clone(listeners[key] or {})
	for _, listener in list do
		task.spawn(listener, value)
	end
end

return ClientStore
