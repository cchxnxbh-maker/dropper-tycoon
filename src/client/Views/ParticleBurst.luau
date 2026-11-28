--!strict
-- ParticleBurst: a one-off spray of sparks at a point (ADR 0025). It only draws; the caller removes the part it returns
-- once the sparks have gone.
--
-- State owned: none; the caller owns the part.
--
-- Usage:
--     local part = ParticleBurst.emit(folder, position, Color3.new(1, 0.9, 0.5), 40)
--     task.delay(1.5, function() part:Destroy() end)

local ParticleBurst = {}

--[[
	Throws `count` sparks from a point.
	@param parent where the part holding the sparks lives
	@param position the world point
	@param color the sparks' colour
	@param count how many
	@return the invisible part holding the emitter
]]
function ParticleBurst.emit(parent: Instance, position: Vector3, color: Color3, count: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 1
	emitter.Speed = NumberRange.new(12, 20)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Lifetime = NumberRange.new(0.6, 1)
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Rate = 0
	emitter.Parent = part
	part.Parent = parent
	emitter:Emit(count)
	return part
end

return ParticleBurst
