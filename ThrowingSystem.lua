local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local Server = ServerScriptService:WaitForChild("Server")
local Projectile = require(Server.GameplaySystems.Physics.Projectile)
local CollisionManager = require(Server.GameplaySystems.Managers.CollisionManager)

local ThrowingSystem = {}
local activeProjectiles = {}
local hitDetectionCallback = nil
local idleBallCallback = nil

local FIXED_DT = 1/60
local accumulator = 0

function ThrowingSystem.getThrowOrigin(character)
	if not character then
		return nil, nil
	end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then
		return nil, nil
	end

	local rightArm = character:FindFirstChild("Right Arm")
	if rightArm then
		local armCFrame = rightArm.CFrame
		local armSize = rightArm.Size
		local handOffset = Vector3.new(0, -armSize.Y / 2, 0)
		local forwardOffset = humanoidRootPart.CFrame.LookVector * 0.5
		local throwOrigin = armCFrame:PointToWorldSpace(handOffset) + forwardOffset
		local throwDirection = humanoidRootPart.CFrame.LookVector
		return throwOrigin, throwDirection
	end

	local rootCFrame = humanoidRootPart.CFrame
	local rightHandOffset = Vector3.new(1.5, 0, 0.5)
	local throwOrigin = rootCFrame:PointToWorldSpace(rightHandOffset)
	local throwDirection = rootCFrame.LookVector
	return throwOrigin, throwDirection
end

function ThrowingSystem.findValidTargets(origin, excludeCharacter)
	local validTargets = {}
	local aimAssist = GameConfig.AimAssist

	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("Humanoid") and descendant.Health > 0 then
			local character = descendant.Parent
			if character and character ~= excludeCharacter then
				local rootPart = character:FindFirstChild("HumanoidRootPart")
				if rootPart then
					local distance = (rootPart.Position - origin).Magnitude
					if distance <= aimAssist.range and distance > 5 then
						table.insert(validTargets, {
							character = character,
							humanoid = descendant,
							rootPart = rootPart,
							distance = distance
						})
					end
				end
			end
		end
	end

	return validTargets
end

function ThrowingSystem.predictTargetPosition(target, timeToTarget)
	if not GameConfig.AimAssist.targetPrediction then
		return target.rootPart.Position
	end

	local velocity = target.rootPart.AssemblyLinearVelocity or Vector3.zero
	if velocity.Magnitude > 1 then
		return target.rootPart.Position + velocity * timeToTarget
	end

	return target.rootPart.Position
end

function ThrowingSystem.getBestTarget(origin, mouseDirection, validTargets, speed)
	if #validTargets == 0 then
		return nil
	end

	local bestTarget = nil
	local bestScore = -math.huge
	local aimAssist = GameConfig.AimAssist

	for _, target in validTargets do
		local targetPos = target.rootPart.Position
		local directionToTarget = (targetPos - origin).Unit
		local dotProduct = mouseDirection:Dot(directionToTarget)
		local angle = math.deg(math.acos(math.clamp(dotProduct, -1, 1)))

		if angle <= aimAssist.angle then
			local angleScore = 1 - (angle / aimAssist.angle)
			local distanceScore = 1 - (target.distance / aimAssist.range)
			local totalScore = angleScore * 0.7 + distanceScore * 0.3

			if totalScore > bestScore then
				bestScore = totalScore
				bestTarget = target
			end
		end
	end

	return bestTarget
end

function ThrowingSystem.applyAimAssist(origin, rawTarget, character, speed)
	if not GameConfig.AimAssist.enabled then
		return rawTarget
	end

	local mouseDirection = (rawTarget - origin).Unit
	local validTargets = ThrowingSystem.findValidTargets(origin, character)

	if #validTargets == 0 then
		return rawTarget
	end

	local bestTarget = ThrowingSystem.getBestTarget(origin, mouseDirection, validTargets, speed)
	if not bestTarget then
		return rawTarget
	end

	local distance = bestTarget.distance
	local timeToTarget = distance / speed
	local predictedPosition = ThrowingSystem.predictTargetPosition(bestTarget, timeToTarget)
	local assistedTarget = predictedPosition + Vector3.new(0, 1.5, 0)

	return assistedTarget, bestTarget.character
end

function ThrowingSystem.calculateDirectThrow(origin, target, speed)
	speed = speed or GameConfig.Throwing.baseSpeed
	local displacement = target - origin
	local distance = displacement.Magnitude

	if distance < 0.1 then
		return Vector3.new(0, 0, speed)
	end

	local timeToTarget = distance / speed
	local direction = displacement.Unit
	local gravityDrop = GameConfig.Physics.gravity * timeToTarget * timeToTarget * 0.5
	local velocity = direction * speed - gravityDrop / timeToTarget

	return velocity
end

function ThrowingSystem.throw(character, target, speed, options)
	if not character then
		return nil
	end

	options = options or {}

	local origin, direction
	if options.origin and typeof(options.origin) == "Vector3" then
		origin = options.origin
		_, direction = ThrowingSystem.getThrowOrigin(character)
	else
		origin, direction = ThrowingSystem.getThrowOrigin(character)
		if not origin or not direction then
			return nil
		end
	end

	if not target then
		target = origin + direction * 50 + Vector3.new(0, 5, 0)
	end

	local ballTemplate = ServerStorage:FindFirstChild("ball")
	if not ballTemplate then
		return nil
	end

	local projectilePart = ballTemplate:Clone()
	projectilePart.Name = "Projectile"
	projectilePart.CanCollide = false
	projectilePart.Anchored = true
	projectilePart.Position = origin
	CollisionManager.setProjectile(projectilePart)
	projectilePart.Parent = workspace

	local velocity = ThrowingSystem.calculateDirectThrow(origin, target, speed)
	local spin = Vector3.zero

	if not velocity or velocity.Magnitude == 0 then
		projectilePart:Destroy()
		return nil
	end

	local projectile = Projectile.new(projectilePart, origin, velocity, spin, character)
	table.insert(activeProjectiles, projectile)

	return projectile
end

local function updatePhysics(dt)
	for i = #activeProjectiles, 1, -1 do
		local projectile = activeProjectiles[i]
		if projectile and projectile.active then
			projectile:update(dt, hitDetectionCallback)
		else
			local removed = table.remove(activeProjectiles, i)
			if removed and idleBallCallback and removed.part and removed.part.Parent then
				for _, descendant in removed.part:GetDescendants() do
					if descendant:IsA("ParticleEmitter") then
						descendant.Enabled = false
						local keypoints = {}
						for j, keypoint in ipairs(descendant.Transparency.Keypoints) do
							table.insert(keypoints, NumberSequenceKeypoint.new(
								keypoint.Time, 1.0, keypoint.Envelope or 0
								))
						end
						descendant.Transparency = NumberSequence.new(keypoints)
					end
				end

				removed.part.Anchored = false
				removed.part.CanCollide = true

				idleBallCallback(removed.part)
			end
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	accumulator = accumulator + dt
	while accumulator >= FIXED_DT do
		updatePhysics(FIXED_DT)
		accumulator = accumulator - FIXED_DT
	end
end)

function ThrowingSystem.registerHitDetection(callback)
	hitDetectionCallback = callback
	return true
end

function ThrowingSystem.registerIdleCallback(callback)
	idleBallCallback = callback
	return true
end

function ThrowingSystem.getActiveProjectiles()
	return activeProjectiles
end

return ThrowingSystem