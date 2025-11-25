local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local AnimationLoader = require(Shared.Utils.AnimationLoader)
local Packets = require(ReplicatedStorage.Shared.Network.Packets)

local Server = ServerScriptService:WaitForChild("Server")
local ThrowingSystem = require(Server.GameplaySystems.Systems.ThrowingSystem)
local CatchSystem = require(Server.GameplaySystems.Systems.CatchSystem)
local DashSystem = require(Server.GameplaySystems.Systems.DashSystem)
local HitboxSystem = require(Server.GameplaySystems.Systems.HitboxSystem)
local MomentumSystem = require(Server.GameplaySystems.Systems.MomentumSystem)
local PickupSystem = require(Server.GameplaySystems.Systems.PickupSystem)
local SpeedCalculator = require(Server.GameplaySystems.Physics.SpeedCalculator)

local GameManager = {}

function GameManager.getPickupSystem()
	return PickupSystem
end

local function playThrowAnimation(character, originalWalkSpeed)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end

	originalWalkSpeed = math.clamp(originalWalkSpeed or humanoid.WalkSpeed, 0, 100)
	humanoid.WalkSpeed = GameConfig.Throwing.throwingWalkSpeed

	local animTrack = AnimationLoader.load(
		character,
		GameConfig.Animations.throw,
		Enum.AnimationPriority.Action,
		false
	)

	if not animTrack then
		return nil
	end

	animTrack:Play(0.1, 1, 1)

	local speedRestored = false
	local function restoreSpeed()
		if speedRestored or not character or not character.Parent then
			return
		end
		speedRestored = true

		local currentHumanoid = character:FindFirstChild("Humanoid")
		if currentHumanoid and currentHumanoid == humanoid and currentHumanoid.Health > 0 then
			humanoid.WalkSpeed = originalWalkSpeed
		end
	end

	local stoppedConnection
	stoppedConnection = animTrack.Stopped:Connect(function()
		restoreSpeed()
		if stoppedConnection then
			stoppedConnection:Disconnect()
		end
	end)

	task.delay(GameConfig.Throwing.throwAnimationDuration, restoreSpeed)
	task.delay(GameConfig.Throwing.throwAnimationDuration * 2, restoreSpeed)

	return animTrack
end

local function preloadAnimationsForCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if not humanoid then
		return
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local throwAnimInstance = Instance.new("Animation")
	throwAnimInstance.AnimationId = GameConfig.Animations.throw

	pcall(function()
		local track = animator:LoadAnimation(throwAnimInstance)
		task.defer(function()
			track:Destroy()
		end)
	end)

	throwAnimInstance:Destroy()
end

function GameManager.initialize(roundSystem)
	HitboxSystem.initialize(ThrowingSystem, DashSystem)
	PickupSystem.initialize()

	ThrowingSystem.registerIdleCallback(function(ballPart)
		PickupSystem.registerIdleBall(ballPart)
	end)

	HitboxSystem.onBallHit(function(thrower, victim, projectile)
		CatchSystem.onBallHit(thrower, victim, projectile)
	end)

	CatchSystem.onBallCaught(function(catcher, thrower, projectile, heldBall)
		MomentumSystem.onSuccessfulCatch(catcher)

		if catcher:IsA("Player") and heldBall then
			PickupSystem.markBallPossession(catcher, heldBall)
		end
	end)

	DashSystem.onDashSuccess(function(player, projectile)
		MomentumSystem.onPerfectDodge(player)
	end)

	CatchSystem.setPickupSystem(PickupSystem)
	CatchSystem.setPlayerHitCallback(function(victim, thrower)
		local playerManager = roundSystem:getPlayerManager()
		playerManager:damagePlayer(victim, thrower)
	end)

	Packets.throw.listen(function(data, player)
		if not PickupSystem.hasBall(player) then
			return
		end

		PickupSystem.removeBall(player)

		local character = player.Character
		if not character or not character:FindFirstChild("HumanoidRootPart") then
			return
		end

		local chargePercent = math.clamp(data.chargePercent, 0, 1)
		local mouseTarget = Vector3.new(data.mouseTargetX, data.mouseTargetY, data.mouseTargetZ)
		local throwDirection = Vector3.new(data.directionX, data.directionY, data.directionZ)
		local clientWalkSpeed = data.walkSpeed

		local momentum = MomentumSystem.getMomentum(player)
		local speed = SpeedCalculator.calculate(chargePercent, momentum)

		local validDirection = nil
		if throwDirection.Magnitude > 0.9 and throwDirection.Magnitude < 1.1 then
			validDirection = throwDirection.Unit
		end

		playThrowAnimation(character, clientWalkSpeed)

		task.delay(GameConfig.Throwing.projectileSpawnTime, function()
			if not character or not character.Parent then
				return
			end

			local origin, _ = ThrowingSystem.getThrowOrigin(character)
			if not origin then
				return
			end

			local finalTarget, targetCharacter
			if validDirection then
				local validTargets = ThrowingSystem.findValidTargets(origin, character)
				if #validTargets > 0 then
					local bestTarget = ThrowingSystem.getBestTarget(origin, validDirection, validTargets, speed)
					if bestTarget then
						local targetDistance = bestTarget.distance
						local timeToTarget = targetDistance / speed
						local predictedPosition = ThrowingSystem.predictTargetPosition(bestTarget, timeToTarget)
						finalTarget = predictedPosition + Vector3.new(0, 1.5, 0)
						targetCharacter = bestTarget.character
					else
						finalTarget = mouseTarget
					end
				else
					finalTarget = mouseTarget
				end
			else
				finalTarget, targetCharacter = ThrowingSystem.applyAimAssist(
					origin,
					mouseTarget,
					character,
					speed
				)
			end

			ThrowingSystem.throw(character, finalTarget, speed, {
				directThrow = true,
				speed = speed,
				origin = origin
			})
		end)
	end)

	Packets.catch.listen(function(data, player)
		CatchSystem.onCatchPressed(player)
	end)

	Packets.dash.listen(function(data, player)
		DashSystem.onDashPressed(player)
	end)

	AnimationLoader.preload({
		GameConfig.Animations.charging,
		GameConfig.Animations.chargedPose,
		GameConfig.Animations.throw,
		GameConfig.Animations.catch,
	})

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			preloadAnimationsForCharacter(character)
			task.wait(1)
		end)
	end)

	return true
end

return GameManager