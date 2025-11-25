local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local PlayerDataUtil = require(ReplicatedStorage.Shared.Utils.PlayerData)
local Packets = require(ReplicatedStorage.Shared.Network.Packets)

local CollisionManager = nil

local PickupSystem = {}
local BallPickedUpEvent = Instance.new("BindableEvent")
local idleBalls = {}
local ballTemplate = nil

local IDLE_BALL_DESTROY_TIME = 30 -- Increased from 5 to 30 seconds

local playerData = PlayerDataUtil.createStore("Pickup", {
	hasBall = false,
	heldBall = nil,
	lastPickupTime = 0,
})

local function canPickupBall(player)
	local data = playerData:get(player)
	if not data then
		return false
	end

	if data.hasBall then
		return false
	end

	local timeSinceLastPickup = tick() - data.lastPickupTime
	if timeSinceLastPickup < GameConfig.Pickup.cooldown then
		return false
	end

	return true
end

local function notifyClient(player, hasBall)
	if not player or not player:IsDescendantOf(Players) then
		return
	end

	pcall(function()
		Packets.possessionChanged.sendTo({
			hasBall = hasBall
		}, player)
	end)
end

local function getBallTemplate()
	if ballTemplate then
		return ballTemplate
	end

	ballTemplate = ServerStorage:FindFirstChild("ball")
	if not ballTemplate then
		error("[PickupSystem] Ball template not found in ServerStorage")
	end

	return ballTemplate
end

local function createHeldBall(player)
	local character = player.Character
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

	local template = getBallTemplate()
	if not template then
		return nil
	end

	local heldBall = template:Clone()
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

	print(string.format("[PickupSystem] Created held ball for %s with %d descendants", 
		player.Name, #heldBall:GetDescendants()))

	return heldBall
end

local function onBallTouched(ball, otherPart)
	if not idleBalls[ball] then
		return
	end

	local idleData = idleBalls[ball]
	local timeSinceIdle = tick() - idleData.becameIdleTime

	-- Wait for ball to settle before allowing pickup
	if timeSinceIdle < GameConfig.Pickup.ballIdleTime then
		return
	end

	local player = Players:GetPlayerFromCharacter(otherPart.Parent)
	if not player then
		return
	end

	if not canPickupBall(player) then
		local data = playerData:get(player)
		if data and data.hasBall then
			print(string.format("[PickupSystem] %s tried to pickup ball but already has one", player.Name))
		else
			print(string.format("[PickupSystem] %s tried to pickup ball but failed cooldown check", player.Name))
		end
		return
	end

	print(string.format("[PickupSystem] %s picked up ball at %s", player.Name, tostring(ball.Position)))
	PickupSystem.giveBallToPlayer(player)
	PickupSystem.removeIdleBall(ball)
end

function PickupSystem.initialize()
	CollisionManager = require(ServerScriptService.Server.GameplaySystems.Managers.CollisionManager)

	local template = getBallTemplate()
	if not template then
		return false
	end

	print(string.format("[PickupSystem] Ball template loaded: %s (%d descendants)", 
		template.Name, #template:GetDescendants()))

	-- Scan workspace for existing balls every 0.5 seconds for faster registration
	task.spawn(function()
		while true do
			task.wait(0.5)
			PickupSystem.scanAndRegisterBalls()
		end
	end)

	return true
end

function PickupSystem.scanAndRegisterBalls()
	local registered = 0

	-- Find all balls in workspace
	for _, descendant in Workspace:GetDescendants() do
		if descendant:IsA("BasePart") and (descendant.Name == "Ball" or descendant.Name == "Projectile") then
			-- Skip if already registered
			if idleBalls[descendant] then
				continue
			end

			-- Skip if it's a held ball (parented to character)
			if descendant.Parent and descendant.Parent:FindFirstChild("Humanoid") then
				continue
			end

			-- Register as pickupable
			PickupSystem.registerIdleBall(descendant)
			registered = registered + 1
		end
	end

	if registered > 0 then
		print(string.format("[PickupSystem] Auto-registered %d new balls", registered))
	end
end

function PickupSystem.spawnBallsForPlayers(players)
	if not players or #players == 0 then
		warn("[PickupSystem] No players provided to spawn balls for")
		return 0
	end

	local template = getBallTemplate()
	if not template then
		return 0
	end

	local spawned = 0
	for _, player in players do
		local character = player.Character
		if not character then
			warn(string.format("[PickupSystem] No character for %s, skipping ball spawn", player.Name))
			continue
		end

		local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
		if not humanoidRootPart then
			warn(string.format("[PickupSystem] No HumanoidRootPart for %s, skipping ball spawn", player.Name))
			continue
		end

		local lookVector = humanoidRootPart.CFrame.LookVector
		local spawnOffset = lookVector * 3
		local spawnPosition = humanoidRootPart.Position + spawnOffset + Vector3.new(0, 2, 0)

		local ball = template:Clone()
		ball.Name = "Ball"
		ball.Position = spawnPosition
		ball.CanCollide = true
		ball.Anchored = false
		ball.Parent = workspace

		print(string.format("[PickupSystem] Spawned ball for %s at %s (%d descendants)", 
			player.Name, tostring(spawnPosition), #ball:GetDescendants()))

		PickupSystem.registerIdleBall(ball)
		spawned = spawned + 1
	end

	print(string.format("[PickupSystem] Spawned %d balls total", spawned))
	return spawned
end

function PickupSystem.registerIdleBall(ball)
	if not ball or not ball:IsA("BasePart") then
		return
	end

	if idleBalls[ball] then
		return
	end

	-- Ensure ball is configured for pickup
	ball.CanCollide = true
	ball.Anchored = false

	local touchConnection = ball.Touched:Connect(function(otherPart)
		onBallTouched(ball, otherPart)
	end)

	-- Use a spawned thread that checks a flag instead of task.delay + task.cancel
	local cancelled = false
	local destroyThread = task.spawn(function()
		task.wait(IDLE_BALL_DESTROY_TIME)
		if not cancelled and idleBalls[ball] then
			print(string.format("[PickupSystem] Auto-destroying idle ball after %ds", IDLE_BALL_DESTROY_TIME))
			PickupSystem.removeIdleBall(ball)
		end
	end)

	idleBalls[ball] = {
		becameIdleTime = tick(),
		touchConnection = touchConnection,
		destroyThread = destroyThread,
		cancelFlag = function() cancelled = true end,
	}

	print(string.format("[PickupSystem] Registered idle ball: %s at %s (pickupable in %.1fs, auto-destroy in %ds)", 
		ball.Name, 
		tostring(ball.Position),
		GameConfig.Pickup.ballIdleTime,
		IDLE_BALL_DESTROY_TIME))
end

function PickupSystem.removeIdleBall(ball)
	if not idleBalls[ball] then
		return
	end

	local idleData = idleBalls[ball]
	if idleData.touchConnection then
		idleData.touchConnection:Disconnect()
	end

	if idleData.cancelFlag then
		idleData.cancelFlag()
	end

	idleBalls[ball] = nil

	if ball and ball.Parent then
		ball:Destroy()
	end

	print(string.format("[PickupSystem] Removed idle ball: %s", ball.Name))
end

function PickupSystem.giveBallToPlayer(player)
	if not player or not player:IsDescendantOf(Players) then
		return false
	end

	local data = playerData:get(player)
	if not data then
		return false
	end

	if data.hasBall then
		warn(string.format("[PickupSystem] %s already has a ball", player.Name))
		return false
	end

	local heldBall = createHeldBall(player)
	if not heldBall then
		warn(string.format("[PickupSystem] Failed to create held ball for %s", player.Name))
		return false
	end

	data.hasBall = true
	data.heldBall = heldBall
	data.lastPickupTime = tick()

	notifyClient(player, true)
	BallPickedUpEvent:Fire(player)

	print(string.format("[PickupSystem] %s now has a ball", player.Name))

	return true
end

function PickupSystem.removeBall(player)
	if not player or not player:IsDescendantOf(Players) then
		return false
	end

	local data = playerData:get(player)
	if not data then
		return false
	end

	if not data.hasBall then
		return false
	end

	if data.heldBall and data.heldBall.Parent then
		data.heldBall:Destroy()
	end

	data.hasBall = false
	data.heldBall = nil

	notifyClient(player, false)

	print(string.format("[PickupSystem] %s no longer has a ball", player.Name))

	return true
end

function PickupSystem.markBallPossession(player, ballPart)
	if not player or not player:IsDescendantOf(Players) then
		return false
	end

	local data = playerData:get(player)
	if not data then
		return false
	end

	data.hasBall = true
	data.heldBall = ballPart
	data.lastPickupTime = tick()

	notifyClient(player, true)

	print(string.format("[PickupSystem] %s possession marked (caught ball)", player.Name))

	return true
end

function PickupSystem.hasBall(player)
	if not player or not player:IsDescendantOf(Players) then
		return false
	end

	local data = playerData:get(player)
	return data and data.hasBall or false
end

function PickupSystem.onBallPickedUp(callback)
	return BallPickedUpEvent.Event:Connect(callback)
end

return PickupSystem