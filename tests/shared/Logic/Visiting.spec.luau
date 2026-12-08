--!strict
-- Specs for Visiting: distance from the camera to a plot's base counts the nearest point of the base's square and its
-- height, and the thinning stride keeps the drawn items at or under the cap, never above the most thinning allowed.

local testkit = require("../../../tools/testkit")
local describe, it, expect = testkit.describe, testkit.it, testkit.expect

local Visiting = require("../../../src/shared/Logic/Visiting")

local HALF = 80

describe("Visiting.distance", function()
	it("is zero on the base and over it", function()
		expect(Visiting.distance(0, 0, 0, HALF)).toBe(0)
		expect(Visiting.distance(HALF, 0, -HALF, HALF)).toBe(0)
		expect(Visiting.distance(10, 0, 20, HALF)).toBe(0)
	end)

	it("counts ten studs beyond one edge as ten", function()
		expect(Visiting.distance(HALF + 10, 0, 0, HALF)).toBe(10)
		expect(Visiting.distance(0, 0, HALF + 10, HALF)).toBe(10)
	end)

	it("measures from a corner along the diagonal", function()
		-- 3 studs past one edge and 4 past the other is a 3-4-5 triangle.
		expect(Visiting.distance(HALF + 3, 0, HALF + 4, HALF)).toBe(5)
	end)

	it("counts height above the base", function()
		expect(Visiting.distance(0, 12, 0, HALF)).toBe(12)
		expect(Visiting.distance(HALF + 3, 12, HALF + 4, HALF)).toBe(13)
	end)

	it("is symmetric for negative x and z", function()
		expect(Visiting.distance(-(HALF + 10), 0, 0, HALF)).toBe(10)
		expect(Visiting.distance(0, 0, -(HALF + 10), HALF)).toBe(10)
		expect(Visiting.distance(-(HALF + 3), 0, -(HALF + 4), HALF)).toBe(5)
	end)
end)

describe("Visiting.stride", function()
	it("draws everything at or under the cap", function()
		expect(Visiting.stride(0, 100, 4)).toBe(1)
		expect(Visiting.stride(50, 100, 4)).toBe(1)
		expect(Visiting.stride(100, 100, 4)).toBe(1)
	end)

	it("draws every second item at twice the cap", function()
		expect(Visiting.stride(200, 100, 4)).toBe(2)
	end)

	it("draws every third item just past twice the cap", function()
		expect(Visiting.stride(201, 100, 4)).toBe(3)
	end)

	it("clamps a huge total to the most thinning allowed", function()
		expect(Visiting.stride(1e9, 100, 4)).toBe(4)
	end)

	it("thins to the most allowed when the cap is zero", function()
		expect(Visiting.stride(50, 0, 4)).toBe(4)
	end)

	it("never thins less than every item when maxStride is below one", function()
		expect(Visiting.stride(200, 100, 0)).toBe(1)
		expect(Visiting.stride(200, 100, -3)).toBe(1)
	end)
end)
