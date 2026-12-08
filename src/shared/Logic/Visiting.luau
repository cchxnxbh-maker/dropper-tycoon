--!strict
-- Visiting: the level of detail rules for drawing items on other players' plots (plan section 4.12, ADR 0035).
--
-- A visited plot is drawn while the camera is within `range` studs of its base, measured to the nearest point of the
-- base's square, not its centre, so walking up to a plot's edge brings its belt to life. When the items on all
-- visited plots would pass the cap, only every second or third item is drawn (`FactorySim.itemsAt`'s `every`), which
-- keeps the belts looking busy at a fraction of the parts.
--
-- Pure Luau: no Roblox types and no clock, so Lune tests it.
--
-- State owned: none.
--
-- Usage:
--     local here = pivot:PointToObjectSpace(camera.CFrame.Position)
--     if Visiting.distance(here.X, here.Y, here.Z, Config.Plots.baseSize / 2) <= Config.Factory.visit.range then
--         local every = Visiting.stride(total, Config.Factory.visit.itemCap, Config.Factory.visit.maxStride)
--     end

local Visiting = {}

--[[
	How far a point is from a plot's base, in studs.
	@param x the point across the plot, in studs from its pivot (the centre of the base's top)
	@param y the point's height above the base's top; below it counts by its depth
	@param z the point along the plot, in studs from its pivot
	@param half half the base's side
	@return 0 on or over the base; otherwise the straight-line distance to its nearest point
]]
function Visiting.distance(x: number, y: number, z: number, half: number): number
	local dx = math.max(math.abs(x) - half, 0)
	local dz = math.max(math.abs(z) - half, 0)
	return math.sqrt(dx * dx + y * y + dz * dz)
end

--[[
	Which items to draw when `total` items want drawing and only about `cap` should be.
	@param total items on all visited plots, unthinned (`FactorySim.countAt`)
	@param cap items allowed before thinning starts
	@param maxStride the most thinning allowed; past it the cap is exceeded rather than the belts emptied
	@return n, meaning draw every n-th item: 1 at or under the cap, never above `maxStride`, never below 1
]]
function Visiting.stride(total: number, cap: number, maxStride: number): number
	if total <= cap then
		return 1
	end
	if cap <= 0 then
		return math.max(maxStride, 1)
	end
	return math.clamp(math.ceil(total / cap), 1, math.max(maxStride, 1))
end

return Visiting
