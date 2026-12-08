--!strict
-- PlotMirrors: the client's copies of other players' factories, one per plot, built from `PlotFactoryState` the same
-- way `FactoryMirror` builds the player's own (ADR 0035). FactoryViewController draws the items on plots the camera
-- is near from them. Pictures only; the server never trusts them.
--
-- State owned: one mirrored sim per other occupied plot, with the server time its step count is anchored to.
--
-- Usage, in Main after ClientNet.init:
--     PlotMirrors.init()
-- From a controller, every frame:
--     for plotIndex, mirror in PlotMirrors.all() do
--         local tick = PlotMirrors.tickAt(mirror, Workspace:GetServerTimeNow())
--     end

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClientNet = require(script.Parent.ClientNet)
local ClientStore = require(script.Parent.ClientStore)
local FactoryMirror = require(script.Parent.FactoryMirror)
local FactorySim = require(Shared:WaitForChild("Logic"):WaitForChild("FactorySim"))
local Remotes = require(Shared:WaitForChild("Network"):WaitForChild("Remotes"))

export type Mirror = {
	sim: FactorySim.Sim,
	-- What the plot's owner owns, so the drawing can find their upgraders.
	owned: { [string]: boolean },
	syncTick: number,
	syncTime: number,
}

type PlotState = ClientStore.Factory & { plotIndex: number }

local PlotMirrors = {}

local mirrors: { [number]: Mirror } = {}

--[[
	Starts following other players' factories. Call once, after `ClientNet.init`.
]]
function PlotMirrors.init()
	ClientNet.on(Remotes.PlotFactoryState, function(payload: PlotState)
		mirrors[payload.plotIndex] = {
			sim = FactoryMirror.build(payload),
			owned = payload.owned,
			syncTick = payload.tick,
			syncTime = payload.serverTime,
		}
	end)
	ClientNet.on(Remotes.PlotFactoryCleared, function(payload: { plotIndex: number })
		mirrors[payload.plotIndex] = nil
	end)
end

--[[
	@return every mirrored plot, by plot index. A mirror is replaced on every new state, so read it again each frame
	instead of keeping it. Do not change the table.
]]
function PlotMirrors.all(): { [number]: Mirror }
	return mirrors
end

--[[
	The step a plot's server sim is at, at a moment of server time.
	@param mirror one entry of `PlotMirrors.all()`
	@param serverTime seconds on `workspace:GetServerTimeNow()`
	@return the step, with a fraction
]]
function PlotMirrors.tickAt(mirror: Mirror, serverTime: number): number
	return mirror.syncTick + (serverTime - mirror.syncTime) * mirror.sim.rate
end

return PlotMirrors
