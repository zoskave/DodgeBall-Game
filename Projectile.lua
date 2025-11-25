local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local Projectile = {}
Projectile.__index = Projectile

function Projectile.new(part, position, velocity, spin, thrower)
	local self = setmetatable({}, Projectile)

	self.part = part
	self.position = position
	self.velocity = velocity or Vector3.zero
	self.spin = spin or Vector3.zero
	self.thrower = thrower
	self.active = true
	self.lastPosition = position
	self.isResting = false
	self.bounceCount = 0

	local physics = GameConfig.Physics
	self.mass = physics.overrideMass or part:GetMass()
	self.radius = physics.overrideRadius or (part.Size.Magnitude / 2)
	self.area = math.pi * self.radius^2

	return self
end

function Projectile:calculateDrag()
	local speed = self.velocity.Magnitude
	if speed < 0.1 then
		return Vector3.zero
	end

	local physics = GameConfig.Physics
	local dragMagnitude = 0.5 * physics.airDensity * physics.dragCoefficient * 
		self.area * speed * speed * physics.dragMultiplier

	return -self.velocity.Unit * dragMagnitude
end

function Projectile:calculateMagnusForce()
	if self.spin.Magnitude < 0.1 then
		return Vector3.zero
	end

	local physics = GameConfig.Physics
	local magnusForce = 0.5 * physics.airDensity * self.area * self.spin:Cross(self.velocity)

	return magnusForce * 0.2
end

function Projectile:integrateExplicitEuler(dt)
	local dragForce = self:calculateDrag()
	local magnusForce = self:calculateMagnusForce()
	local totalForce = GameConfig.Physics.gravity * self.mass + dragForce + magnusForce
	local acceleration = totalForce / self.mass

	self.lastPosition = self.position
	self.position = self.position + self.velocity * dt + 0.5 * acceleration * dt * dt

	local newAcceleration = acceleration
	self.velocity = self.velocity + 0.5 * (acceleration + newAcceleration) * dt
	self.spin = self.spin * 0.91
end

function Projectile:handleCollision(hit, normal, hitPoint)
	local velocityAlongNormal = self.velocity:Dot(normal)

	if velocityAlongNormal < 0 then
		local impactSpeed = math.abs(velocityAlongNormal)

		-- Position ball at contact point + radius + offset
		self.position = hitPoint + normal * (self.radius + 0.1)

		self.bounceCount = self.bounceCount + 1

		-- Enter resting state if:
		-- - Impact is weak (< 5 studs/s)
		-- - Or ball has bounced 3+ times (prevent endless micro-bounces)
		if impactSpeed < 5 or self.bounceCount >= 3 then
			-- Remove velocity into surface, keep tangent velocity
			self.velocity = self.velocity - velocityAlongNormal * normal
			self.velocity = self.velocity * 0.8
			self.isResting = true
			return
		end

		-- Strong impacts: bounce with significant energy loss
		local restitution = GameConfig.Physics.bounceRestitution
		self.velocity = self.velocity - (1 + restitution) * velocityAlongNormal * normal
		self.velocity = self.velocity * 0.7 -- More aggressive damping
		self.spin = self.spin * 0.5
	end
end

function Projectile:checkCollision()
	local direction = self.position - self.lastPosition
	local distance = direction.Magnitude

	if distance < 0.01 then
		return
	end

	local filterList = {self.part}
	if self.thrower then
		table.insert(filterList, self.thrower)
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = filterList
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.IgnoreWater = true
	raycastParams.CollisionGroup = "Projectiles"

	-- Spherecast accounts for ball radius (detects when surface hits, not center)
	local result = workspace:Spherecast(self.lastPosition, self.radius, direction, raycastParams)
	if result then
		self:handleCollision(result.Instance, result.Normal, result.Position)
	end
end

function Projectile:update(dt, hitDetectionCallback)
	if not self.active or not self.part or not self.part.Parent then
		self.active = false
		return
	end

	-- If resting, slide on ground with friction
	if self.isResting then
		-- Apply ground friction (horizontal only)
		self.velocity = Vector3.new(
			self.velocity.X * 0.9,
			0,
			self.velocity.Z * 0.9
		)
		self.position = self.position + self.velocity * dt

		-- Snap to ground to prevent floating/sinking
		local raycastParams = RaycastParams.new()
		raycastParams.FilterDescendantsInstances = {self.part}
		raycastParams.FilterType = Enum.RaycastFilterType.Exclude
		raycastParams.CollisionGroup = "Projectiles"

		-- Cast from above ball center down to find ground
		local result = workspace:Raycast(
			self.position + Vector3.new(0, self.radius + 0.5, 0),
			Vector3.new(0, -(self.radius * 2 + 1), 0),
			raycastParams
		)

		if result then
			-- Position center one radius above ground + offset
			self.position = Vector3.new(
				self.position.X,
				result.Position.Y + self.radius + 0.1,
				self.position.Z
			)
		end

		self.part.CFrame = CFrame.new(self.position)

		if self.velocity.Magnitude < 0.5 then
			self.active = false
			self.velocity = Vector3.zero
		end
		return
	end

	local oldPosition = self.lastPosition
	self:integrateExplicitEuler(dt)

	if hitDetectionCallback and self.active then
		local success = pcall(hitDetectionCallback, self, oldPosition, self.position)
		if not success then
			self.active = false
		end
	end

	if self.active then
		self:checkCollision()
		self.part.CFrame = CFrame.new(self.position)
	end

	-- Deactivate if velocity is very low
	if self.active and self.velocity.Magnitude < 0.5 then
		self.active = false
		self.velocity = Vector3.zero
	end
end

function Projectile:destroy()
	self.active = false
	if self.part and self.part.Parent then
		self.part:Destroy()
	end
	self.part = nil
end

return Projectile