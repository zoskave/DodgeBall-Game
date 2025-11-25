local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local PlayerDataUtil = require(ReplicatedStorage.Shared.Utils.PlayerData)
local AnimationLoader = require(ReplicatedStorage.Shared.Utils.AnimationLoader)

local CollisionManager = nil

local CatchSystem = {}

local BallCaughtEvent = Instance.new("BindableEvent")
local onPlayerHitCallback = nil
local pickupSystemRef = nil

local playerData = PlayerDataUtil.createStore("Catch", {
	windowActive = false,
	windowStartTime = 0,
	catchPressed = false,
})

local function hasCatchWindow(player)
	local data = playerData:get(player)
	if not data or not data.windowActive then
		return false
	end

	local elapsed = tick() - data.windowStartTime
	if elapsed > GameConfig.Catch.windowDuration then
		data.windowActive = false
		return false
	end

	return true
end

local function isValidCatch(thrower, catcher, projectile)
	if not hasCatchWindow(catcher) then
		return false, "no_catch_window"
	end

	if pickupSystemRef and pickupSystemRef.hasBall(catcher) then
		return false, "victim_has_ball"
	end

	if not GameConfig.Catch.canCatchOwnTeam and thrower == catcher then
		return false, "same_player"
	end

	local catcherCharacter = catcher.Character
	if not catcherCharacter then
		return false, "no_character"
	end

	local catcherRoot = catcherCharacter:FindFirstChild("HumanoidRootPart")
	if not catcherRoot then
		return false, "no_root_part"
	end

	local distance = (projectile.position - catcherRoot.Position).Magnitude
	if distance > GameConfig.Catch.radius then
		return false, "too_far"
	end

	return true, "valid"
end

local function transferBallToCatcher(catcher, projectile)
	local character = catcher.Character
	if not character then
		return nil
	end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then
		return nil
	end

	local rightArm = character:FindFirstChild("Right Arm")
	local ballPosition

	if rightArm then
		local armCFrame = rightArm.CFrame
		local armSize = rightArm.Size
		local handOffset = Vector3.new(0, -armSize.Y / 2, 0)
		ballPosition = armCFrame:PointToWorldSpace(handOffset)
	else
		local rootCFrame = humanoidRootPart.CFrame
		local rightHandOffset = Vector3.new(1.5, 0, 0.5)
		ballPosition = rootCFrame:PointToWorldSpace(rightHandOffset)
	end

	local ballTemplate = ServerStorage:FindFirstChild("ball")
	if not ballTemplate then
		warn("[CatchSystem] Ball template not found in ServerStorage")
		return nil
	end

	local heldBall = ballTemplate:Clone()
	heldBall.Name = "HeldBall"
	heldBall.CanCollide = false
	heldBall.Anchored = false
	heldBall.Position = ballPosition

	if CollisionManager then
		CollisionManager.setProjectile(heldBall)
	end

	heldBall.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = heldBall
	weld.Part1 = rightArm or humanoidRootPart
	weld.Parent = heldBall

	-- Safely destroy projectile with type checking
	if projectile then
		if type(projectile) == "table" and projectile.destroy and type(projectile.destroy) == "function" then
			pcall(function()
				projectile:destroy()
			end)
		elseif projectile.part and projectile.part.Parent then
			projectile.active = false
			projectile.part:Destroy()
		end
	end

	print(string.format("[CatchSystem] Ball transferred to %s's hand (%d descendants)", 
		catcher.Name, #heldBall:GetDescendants()))

	return heldBall
end

function CatchSystem.onCatchPressed(player)
	local data = playerData:get(player)
	if not data then
		return
	end

	data.windowActive = true
	data.windowStartTime = tick()
	data.catchPressed = true

	task.delay(GameConfig.Catch.windowDuration, function()
		if data.windowStartTime == tick() - GameConfig.Catch.windowDuration then
			data.windowActive = false
			data.catchPressed = false
		end
	end)
end

function CatchSystem.setPlayerHitCallback(callback)
	onPlayerHitCallback = callback
end

function CatchSystem.setPickupSystem(pickupSystem)
	pickupSystemRef = pickupSystem

	if not CollisionManager then
		CollisionManager = require(ServerScriptService.Server.GameplaySystems.Managers.CollisionManager)
	end
end

function CatchSystem.onBallHit(thrower, victim, projectile)
	if not thrower or not victim or not projectile then
		return
	end

	local isValid, reason = isValidCatch(thrower, victim, projectile)

	if isValid then
		AnimationLoader.playWithCleanup(
			victim.Character, 
			GameConfig.Animations.catch,
			Enum.AnimationPriority.Action,
			false,
			0
		)

		if GameConfig.Catch.transferBallOnCatch then
			local heldBall = transferBallToCatcher(victim, projectile)
			if heldBall then
				print(string.format("[CatchSystem] CATCH! %s caught %s's throw", 
					victim.Name, thrower.Name))
				BallCaughtEvent:Fire(victim, thrower, projectile, heldBall)
			end
		elseif GameConfig.Catch.destroyBallOnCatch then
			if projectile.part and projectile.part.Parent then
				projectile:destroy()
			end
			BallCaughtEvent:Fire(victim, thrower, projectile)
		else
			BallCaughtEvent:Fire(victim, thrower, projectile)
		end
	else
		projectile.active = false

		print(string.format("[CatchSystem] HIT! %s hit by %s (reason: %s)", 
			victim.Name, thrower.Name, reason))

		if onPlayerHitCallback then
			onPlayerHitCallback(victim, thrower)
		end
	end
end

function CatchSystem.onBallCaught(callback)
	return BallCaughtEvent.Event:Connect(callback)
end

function CatchSystem.hasCatchWindow(player)
	return hasCatchWindow(player)
end

return CatchSystem