local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local AnimationLoader = require(Shared.Utils.AnimationLoader)
local Packets = require(Shared.Network.Packets)

local InputController = {}
local hasBall = false
local canThrow = true
local canCatch = true
local canDash = true

local isCharging = false
local chargeStartTime = 0
local currentCharge = 0
local isFullyCharged = false
local isBlending = false

local chargingAnimationTrack = nil
local chargedPoseTrack = nil
local originalWalkSpeed = nil

local THROW_COOLDOWN = 0.3
local CATCH_COOLDOWN = 0.5

local BLEND_START_PERCENT = 0.8
local BLEND_END_PERCENT = 1.0

local ChargeIndicator
local ChargeVFX
local AimIndicator
local CatchIndicator
local DashIndicator

local cachedCharacter = nil
local cachedHumanoid = nil

local function getMouseTarget()
	local player = Players.LocalPlayer
	local mouse = player:GetMouse()
	if not mouse then
		return nil
	end

	local mouseRay = workspace.CurrentCamera:ScreenPointToRay(mouse.X, mouse.Y)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = {player.Character}
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude

	local result = workspace:Raycast(mouseRay.Origin, mouseRay.Direction * 1000, raycastParams)
	if result then
		return result.Position
	end

	return mouseRay.Origin + mouseRay.Direction * 500
end

local function loadChargingAnimation()
	local player = Players.LocalPlayer
	if not player or not cachedCharacter then
		return nil
	end

	return AnimationLoader.load(
		cachedCharacter,
		GameConfig.Animations.charging,
		Enum.AnimationPriority.Action,
		false
	)
end

local function loadChargedPose()
	local player = Players.LocalPlayer
	if not player or not cachedCharacter then
		return nil
	end

	return AnimationLoader.load(
		cachedCharacter,
		GameConfig.Animations.chargedPose,
		Enum.AnimationPriority.Action,
		true
	)
end

local function playChargeAnimation()
	if not cachedCharacter or not cachedHumanoid then
		return
	end

	isFullyCharged = false
	isBlending = false

	if not originalWalkSpeed then
		originalWalkSpeed = cachedHumanoid.WalkSpeed
	end
	cachedHumanoid.WalkSpeed = GameConfig.Movement.chargingWalkSpeed

	chargingAnimationTrack = loadChargingAnimation()
	if chargingAnimationTrack then
		chargingAnimationTrack:Play(0.1, 1, 0)
		chargingAnimationTrack.TimePosition = 0
	end
end

local function startBlendToChargedPose()
	if not chargedPoseTrack then
		chargedPoseTrack = loadChargedPose()
		if chargedPoseTrack then
			chargedPoseTrack:Play(0, 1, 1)
			chargedPoseTrack:AdjustWeight(0)
		end
	end

	isBlending = true
end

local function completeBlendToChargedPose()
	if chargedPoseTrack then
		chargedPoseTrack:AdjustWeight(1)
	end

	if chargingAnimationTrack then
		chargingAnimationTrack:Stop(0.1)
		chargingAnimationTrack = nil
	end

	isFullyCharged = true
	isBlending = false
end

local function stopChargeAnimation()
	if chargingAnimationTrack then
		chargingAnimationTrack:Stop(0.2)
		chargingAnimationTrack = nil
	end

	if chargedPoseTrack then
		chargedPoseTrack:Stop(0.2)
		chargedPoseTrack = nil
	end

	isFullyCharged = false
	isBlending = false

	if cachedCharacter and cachedHumanoid and originalWalkSpeed then
		cachedHumanoid.WalkSpeed = originalWalkSpeed
		originalWalkSpeed = nil
	end
end

local function updateChargeAnimation()
	if not isCharging or not hasBall then
		if isCharging and not hasBall then
			stopChargeAnimation()
			isCharging = false
			currentCharge = 0
		end
		return
	end

	if not cachedCharacter or not cachedHumanoid then
		return
	end

	if cachedHumanoid.WalkSpeed ~= GameConfig.Movement.chargingWalkSpeed then
		cachedHumanoid.WalkSpeed = GameConfig.Movement.chargingWalkSpeed
	end

	local elapsedTime = tick() - chargeStartTime
	local chargePercent = math.clamp(elapsedTime / GameConfig.Throwing.maxChargeTime, 0, 1)

	if chargePercent < BLEND_START_PERCENT then
		if chargingAnimationTrack and chargingAnimationTrack.IsPlaying then
			local targetTimePosition = chargePercent * GameConfig.Animations.chargingDuration
			chargingAnimationTrack.TimePosition = targetTimePosition
		end
	elseif chargePercent >= BLEND_START_PERCENT and chargePercent < BLEND_END_PERCENT then
		if not isBlending then
			startBlendToChargedPose()
		end

		if chargingAnimationTrack and chargingAnimationTrack.IsPlaying then
			local targetTimePosition = chargePercent * GameConfig.Animations.chargingDuration
			chargingAnimationTrack.TimePosition = targetTimePosition
		end

		local blendRange = BLEND_END_PERCENT - BLEND_START_PERCENT
		local blendProgress = (chargePercent - BLEND_START_PERCENT) / blendRange
		local easedWeight = blendProgress * blendProgress

		if chargingAnimationTrack then
			chargingAnimationTrack:AdjustWeight(1 - easedWeight)
		end
		if chargedPoseTrack then
			chargedPoseTrack:AdjustWeight(easedWeight)
		end
	elseif chargePercent >= BLEND_END_PERCENT and not isFullyCharged then
		completeBlendToChargedPose()
	end
end

local function executeThrow()
	if not canThrow or not hasBall then
		return
	end

	local player = Players.LocalPlayer
	if not player or not cachedCharacter then
		return
	end

	canThrow = false
	isCharging = false

	local mouseTarget = getMouseTarget()
	local throwDirection = Vector3.new(0, 0, 0)

	if mouseTarget then
		local camera = workspace.CurrentCamera
		local cameraPosition = camera.CFrame.Position
		throwDirection = (mouseTarget - cameraPosition).Unit
	end

	local currentWalkSpeed = GameConfig.Movement.normalWalkSpeed
	if cachedHumanoid then
		currentWalkSpeed = cachedHumanoid.WalkSpeed
	end

	Packets.throw.send({
		chargePercent = currentCharge,
		mouseTargetX = mouseTarget.X,
		mouseTargetY = mouseTarget.Y,
		mouseTargetZ = mouseTarget.Z,
		directionX = throwDirection.X,
		directionY = throwDirection.Y,
		directionZ = throwDirection.Z,
		walkSpeed = currentWalkSpeed,
	})

	currentCharge = 0

	task.delay(THROW_COOLDOWN, function()
		canThrow = true
	end)
end

local function cleanupCharacterState()
	isCharging = false
	isFullyCharged = false
	isBlending = false
	currentCharge = 0
	originalWalkSpeed = nil

	if chargingAnimationTrack then
		chargingAnimationTrack:Stop(0)
		chargingAnimationTrack = nil
	end

	if chargedPoseTrack then
		chargedPoseTrack:Stop(0)
		chargedPoseTrack = nil
	end

	canThrow = true
	canCatch = true
	canDash = true

	cachedCharacter = nil
	cachedHumanoid = nil
end

local function setupWalkSpeedFailsafe()
	task.spawn(function()
		local NORMAL_WALKSPEED = GameConfig.Movement.normalWalkSpeed
		local CHECK_INTERVAL = 0.5

		while true do
			task.wait(CHECK_INTERVAL)

			if cachedCharacter and cachedHumanoid and cachedHumanoid.Health > 0 then
				if not isCharging and cachedHumanoid.WalkSpeed == GameConfig.Movement.chargingWalkSpeed then
					cachedHumanoid.WalkSpeed = NORMAL_WALKSPEED
				end
			end
		end
	end)
end

function InputController.initialize()
	local player = Players.LocalPlayer

	ChargeIndicator = require(script.Parent.Parent.Components.ChargeIndicator)
	ChargeVFX = require(script.Parent.Parent.Components.ChargeVFX)
	AimIndicator = require(script.Parent.Parent.Components.AimIndicator)
	CatchIndicator = require(script.Parent.Parent.Components.CatchIndicator)
	DashIndicator = require(script.Parent.Parent.Components.DashIndicator)

	AnimationLoader.preload({
		GameConfig.Animations.charging,
		GameConfig.Animations.chargedPose,
		GameConfig.Animations.throw,
	})

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if canThrow and hasBall then
				isCharging = true
				chargeStartTime = tick()
				currentCharge = 0
				playChargeAnimation()
				ChargeIndicator.startCharging()
				ChargeVFX.startCharging()
			end
		elseif input.KeyCode == Enum.KeyCode.Q then
			if canDash then
				Packets.dash.send({
					timestamp = tick(),
				})

				DashIndicator.show()

				canDash = false

				task.delay(GameConfig.Dodge.cooldown, function()
					canDash = true
				end)
			end
		elseif input.KeyCode == Enum.KeyCode.F then
			if canCatch then
				Packets.catch.send({
					timestamp = tick(),
				})

				CatchIndicator.show()

				canCatch = false
				task.delay(CATCH_COOLDOWN, function()
					canCatch = true
				end)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input, gameProcessed)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if isCharging then
				local elapsedTime = tick() - chargeStartTime
				currentCharge = math.clamp(elapsedTime / GameConfig.Throwing.maxChargeTime, 0, 1)
				stopChargeAnimation()
				ChargeIndicator.stopCharging()
				ChargeVFX.stopCharging()
				isCharging = false

				if not gameProcessed then
					executeThrow()
				else
					currentCharge = 0
				end
			end
		end
	end)

	RunService.RenderStepped:Connect(updateChargeAnimation)

	Packets.possessionChanged.listen(function(data)
		hasBall = data.hasBall
		AimIndicator.setPossession(hasBall)
		ChargeVFX.onPossessionChanged(hasBall)
	end)

	player.CharacterAdded:Connect(function(character)
		cleanupCharacterState()
		cachedCharacter = character
		cachedHumanoid = character:WaitForChild("Humanoid", 5)

		if cachedHumanoid then
			cachedHumanoid.WalkSpeed = GameConfig.Movement.normalWalkSpeed
		end
	end)

	if player.Character then
		cachedCharacter = player.Character
		cachedHumanoid = cachedCharacter:FindFirstChildOfClass("Humanoid")
		if cachedHumanoid then
			cachedHumanoid.WalkSpeed = GameConfig.Movement.normalWalkSpeed
		end
	end

	setupWalkSpeedFailsafe()

	return true
end

return InputController