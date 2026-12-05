--!strict
-- AudioGate: decides whether one more copy of a sound may start (plan section 4.6, ADR 0032). Each sound has a rate cap
-- (`gap`, the fewest seconds between two starts) and a concurrency cap (`playing`, the most copies heard at once), so
-- a long belt of droppers or a fast clicker never stacks into noise. Time comes in as `now`, never read here.
--
-- Pure Luau: the client's SoundController asks it before every play; Lune tests drive it by hand.
--
-- State owned: none. Each gate is a small table owned by whoever made it.
--
-- Usage:
--     local gate = AudioGate.new()
--     if AudioGate.try(gate, "OreDrop", { gap = 0.1, playing = 4 }, now, length) then sound:Play() end

export type Caps = { gap: number, playing: number }
export type Gate = {
	-- When each sound last started.
	last: { [string]: number },
	-- When each copy of each sound that may still be heard ends.
	ends: { [string]: { number } },
}

local AudioGate = {}

--[[
	Makes an empty gate: every sound may start.
	@return the gate
]]
function AudioGate.new(): Gate
	return { last = {}, ends = {} }
end

--[[
	Starts a sound if its caps allow, and records it.
	A `now` earlier than the last start (a clock that stepped back) is treated as a fresh start, so the sound is never
	stuck silent.
	@param gate the gate
	@param name the sound's name
	@param caps `gap` in seconds and `playing`, a count of at least 1
	@param now the current time in seconds
	@param length how long this copy will be heard, in seconds; 0 or less when unknown, which counts it as `gap` long
	@return true when the sound may start now; it is then recorded as playing
]]
function AudioGate.try(gate: Gate, name: string, caps: Caps, now: number, length: number): boolean
	local last = gate.last[name]
	local ends = gate.ends[name]
	if ends == nil then
		ends = {}
		gate.ends[name] = ends
	end
	if last ~= nil and now < last then
		table.clear(ends)
		last = nil
	end
	if last ~= nil and now - last < caps.gap then
		return false
	end
	-- Forget copies that have ended, keeping the list in order.
	local kept = 0
	for _, ending in ends do
		if ending > now then
			kept += 1
			ends[kept] = ending
		end
	end
	for index = #ends, kept + 1, -1 do
		ends[index] = nil
	end
	if kept >= caps.playing then
		return false
	end
	gate.last[name] = now
	table.insert(ends, now + (if length > 0 then length else caps.gap))
	return true
end

return AudioGate
