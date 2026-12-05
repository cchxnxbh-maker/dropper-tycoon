--!strict
-- Specs for AudioGate: the gap between starts, the cap on copies at once, unknown lengths, separate sounds and a clock
-- that steps back.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local AudioGate = require("../../../src/shared/Logic/AudioGate")

describe("AudioGate", function()
	it("lets a sound start, then holds it back until the gap has passed", function()
		local gate = AudioGate.new()
		local caps = { gap = 0.5, playing = 10 }
		expect(AudioGate.try(gate, "Click", caps, 0, 0.1)).toBe(true)
		expect(AudioGate.try(gate, "Click", caps, 0.4, 0.1)).toBe(false)
		expect(AudioGate.try(gate, "Click", caps, 0.5, 0.1)).toBe(true)
	end)

	it("never plays more copies at once than the cap", function()
		local gate = AudioGate.new()
		local caps = { gap = 0, playing = 3 }
		local started = 0
		-- A hundred droppers at once, each copy two seconds long.
		for _ = 1, 100 do
			if AudioGate.try(gate, "OreDrop", caps, 0, 2) then
				started += 1
			end
		end
		expect(started).toBe(3)
		expect(AudioGate.try(gate, "OreDrop", caps, 1.9, 2)).toBe(false)
		-- Once the first copies end, new ones may start.
		expect(AudioGate.try(gate, "OreDrop", caps, 2, 2)).toBe(true)
	end)

	it("counts a copy of unknown length as one gap long", function()
		local gate = AudioGate.new()
		local caps = { gap = 0.2, playing = 1 }
		expect(AudioGate.try(gate, "Drop", caps, 0, 0)).toBe(true)
		expect(AudioGate.try(gate, "Drop", caps, 0.1, 0)).toBe(false)
		expect(AudioGate.try(gate, "Drop", caps, 0.2, 0)).toBe(true)
	end)

	it("keeps each sound's caps separate", function()
		local gate = AudioGate.new()
		local caps = { gap = 1, playing = 1 }
		expect(AudioGate.try(gate, "Purchase", caps, 0, 1)).toBe(true)
		expect(AudioGate.try(gate, "Reward", caps, 0, 1)).toBe(true)
		expect(AudioGate.try(gate, "Purchase", caps, 0.5, 1)).toBe(false)
	end)

	it("is never stuck silent when the clock steps back", function()
		local gate = AudioGate.new()
		local caps = { gap = 1, playing = 1 }
		expect(AudioGate.try(gate, "Click", caps, 100, 5)).toBe(true)
		expect(AudioGate.try(gate, "Click", caps, 3, 5)).toBe(true)
		expect(AudioGate.try(gate, "Click", caps, 3.5, 5)).toBe(false)
	end)

	it("allows exactly one start a gap over a long run of spam", function()
		local gate = AudioGate.new()
		local caps = { gap = 0.25, playing = 8 }
		local started = 0
		for frame = 0, 599 do
			if AudioGate.try(gate, "Click", caps, frame / 60, 0.1) then
				started += 1
			end
		end
		-- Ten seconds of a start asked for every frame.
		expect(started).toBe(40)
	end)
end)
