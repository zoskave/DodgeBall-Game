local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local PlayerDataUtil = require(ReplicatedStorage.Shared.Utils.PlayerData)
local AnimationLoader = require(ReplicatedStorage.Shared.Utils.AnimationLoader)

local DashSystem = {}
local DodgeSuccessEvent = Instance.new("BindableEvent")

local playerData = PlayerDataUtil.createStore("Dodge", {
	windowActive = false,
	windowStartTime = 0,
	isInvulnerable = false,
	lastDodgeTime = 0,
	invulnerabilityEndTime = 0,
})

local function hasActiveWindow(player)
	local data = playerData:get(player)
	if not data or not data.windowActive then
		return false
	end

	local elapsed = tick() - data.windowStartTime
	if elapsed > GameConfig.Dodge.windowDuration then
		data.windowActive = false
		return false
	end

	return true
end

local function isInvulnerable(player)
	local data = playerData:get(player)
	if not data then
		return false
	end

	if data.isInvulnerable and tick() >= data.invulnerabilityEndTime then
		data.isInvulnerable = false
	end

	return data.isInvulnerable
end

local function determineDodgeDirection(character)
	if not character then
		return "right"
	end

	local humanoid = character:FindFirstChild("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart then
		return "right"
	end

	local moveDirection = humanoid.MoveDirection
	if moveDirection.Magnitude < 0.1 then
		return "right"
	end

	local rightVector = rootPart.CFrame.RightVector
	local dotProduct = moveDirection:Dot(rightVector)

	if dotProduct < -0.1 then
		return "left"
	end

	return "right"
end

local function playDodgeAnimation(character, direction)
	local animationId = direction == "left" 
		and GameConfig.Dodge.leftDodgeAnimation 
		or GameConfig.Dodge.rightDodgeAnimation

	local track = AnimationLoader.load(
		character,
		animationId,
		Enum.AnimationPriority.Action,
		false
	)

	if not track then
		return nil
	end

	local fadeIn = GameConfig.Dodge.animationFadeIn
	local hold = GameConfig.Dodge.animationHold
	local fadeOut = GameConfig.Dodge.animationFadeOut

	track:Play(fadeIn, 1, 1)

	task.delay(fadeIn + hold, function()
		if track and track.IsPlaying then
			track:Stop(fadeOut)
		end
	end)

	return track
end

local function spawnDodgeVFX(character)
	if not GameConfig.VFX.dashEnabled then
		return
	end

	local vfxFolder = ServerStorage:FindFirstChild(GameConfig.VFX.dashFolderName)
	if not vfxFolder then
		return
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart then
		return
	end

	local vfxPart = Instance.new("Part")
	vfxPart.Name = "DodgeVFXPart"
	vfxPart.Size = GameConfig.VFX.dashPartSize
	vfxPart.CFrame = rootPart.CFrame * CFrame.new(GameConfig.VFX.dashPartOffset)
	vfxPart.Anchored = false
	vfxPart.CanCollide = false
	vfxPart.Transparency = 1
	vfxPart.Material = Enum.Material.ForceField
	vfxPart.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = vfxPart
	weld.Part1 = rootPart
	weld.Parent = vfxPart

	local emitters = {}
	local maxLifetime = 0

	for _, child in vfxFolder:GetChildren() do
		if child:IsA("ParticleEmitter") then
			local emitter = child:Clone()
			emitter.Enabled = false
			emitter.Parent = vfxPart
			table.insert(emitters, emitter)

			if emitter.Lifetime.Max > maxLifetime then
				maxLifetime = emitter.Lifetime.Max
			end
		end
	end

	if #emitters > 0 then
		task.wait()
		for _, emitter in emitters do
			emitter:Emit(GameConfig.VFX.dashEmitCount)
		end
		Debris:AddItem(vfxPart, maxLifetime + 0.2)
	else
		vfxPart:Destroy()
	end
end

function DashSystem.canActivateWindow(player)
	if not player or not player.Character then
		return false, "no_character"
	end

	local character = player.Character
	local humanoid = character:FindFirstChild("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false, "dead"
	end

	local data = playerData:get(player)
	if not data then
		return false, "no_data"
	end

	if data.windowActive then
		return false, "window_already_active"
	end

	if data.isInvulnerable then
		return false, "still_invulnerable"
	end

	local timeSinceLastDodge = tick() - data.lastDodgeTime
	if timeSinceLastDodge < GameConfig.Dodge.cooldown then
		return false, "cooldown"
	end

	return true, "valid"
end

function DashSystem.onDashPressed(player)
	local canActivate, reason = DashSystem.canActivateWindow(player)
	if not canActivate then
		return false, reason
	end

	local data = playerData:get(player)
	if not data then
		return false, "no_data"
	end

	data.windowActive = true
	data.windowStartTime = tick()
	data.lastDodgeTime = tick()

	task.delay(GameConfig.Dodge.windowDuration, function()
		local currentData = playerData:get(player)
		if currentData and currentData.windowActive then
			local elapsed = tick() - currentData.windowStartTime
			if elapsed >= GameConfig.Dodge.windowDuration then
				currentData.windowActive = false
			end
		end
	end)

	return true, "window_activated"
end

function DashSystem.onBallDashed(player, projectile)
	if not hasActiveWindow(player) then
		return false
	end

	local character = player.Character
	if not character then
		return false
	end

	local data = playerData:get(player)
	if not data then
		return false
	end

	local direction = determineDodgeDirection(character)

	data.windowActive = false
	data.isInvulnerable = true
	data.invulnerabilityEndTime = tick() + GameConfig.Dodge.iframeDuration

	playDodgeAnimation(character, direction)
	spawnDodgeVFX(character)

	local throwerName = "unknown"
	if projectile.thrower then
		local throwerPlayer = Players:GetPlayerFromCharacter(projectile.thrower)
		if throwerPlayer then
			throwerName = throwerPlayer.Name
		end
	end

	print(string.format("[DodgeSystem] SUCCESS! %s dodged %s's throw (%s)", 
		player.Name, throwerName, direction))

	DodgeSuccessEvent:Fire(player, projectile, direction)

	task.delay(GameConfig.Dodge.iframeDuration, function()
		local currentData = playerData:get(player)
		if currentData and tick() >= currentData.invulnerabilityEndTime then
			currentData.isInvulnerable = false
		end
	end)

	return true
end

function DashSystem.hasDashWindow(player)
	return hasActiveWindow(player)
end

function DashSystem.isInvulnerable(player)
	return isInvulnerable(player)
end

function DashSystem.getCooldownRemaining(player)
	local data = playerData:get(player)
	if not data then
		return 0
	end

	local timeSinceLastDodge = tick() - data.lastDodgeTime
	return math.max(0, GameConfig.Dodge.cooldown - timeSinceLastDodge)
end

function DashSystem.getWindowRemaining(player)
	local data = playerData:get(player)
	if not data or not data.windowActive then
		return 0
	end

	local elapsed = tick() - data.windowStartTime
	return math.max(0, GameConfig.Dodge.windowDuration - elapsed)
end

function DashSystem.onDashSuccess(callback)
	return DodgeSuccessEvent.Event:Connect(callback)
end

return DashSystem