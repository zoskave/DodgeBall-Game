local Players = game:GetService("Players")
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

local HitboxSystem = {}
local BallHitEvent = Instance.new("BindableEvent")
local hitCooldowns = {}
local DashSystem = nil

local COOLDOWN_DURATION = 0.5

local function canHitPlayer(projectile, player)
	-- Only check invulnerability from successful dash
	-- Dash window check is done later to allow ball detection for dodging
	if DashSystem and DashSystem.isInvulnerable(player) then
		return false
	end

	if not hitCooldowns[projectile] then
		return true
	end

	local lastHitTime = hitCooldowns[projectile][player]
	if not lastHitTime then
		return true
	end

	return (tick() - lastHitTime) >= COOLDOWN_DURATION
end

local function markPlayerHit(projectile, player)
	if not hitCooldowns[projectile] then
		hitCooldowns[projectile] = {}
	end
	hitCooldowns[projectile][player] = tick()
end

local function getValidPlayers()
	local validPlayers = {}

	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			local humanoid = character:FindFirstChild("Humanoid")
			local rootPart = character:FindFirstChild("HumanoidRootPart")

			if humanoid and humanoid.Health > 0 and rootPart then
				table.insert(validPlayers, {
					player = player,
					character = character,
					humanoid = humanoid,
					rootPart = rootPart
				})
			end
		end
	end

	return validPlayers
end

local function sweptSphereCheck(projectile, oldPos, newPos, playerData)
	if projectile.thrower == playerData.character then
		return false, math.huge, nil
	end

	if not canHitPlayer(projectile, playerData.player) then
		return false, math.huge, nil
	end

	if projectile.velocity.Magnitude < GameConfig.Hitbox.minHitSpeed then
		return false, math.huge, nil
	end

	local targetPos = playerData.rootPart.Position
	local pathLength = (newPos - oldPos).Magnitude
	local distToTarget = (targetPos - oldPos).Magnitude

	if distToTarget > (pathLength + GameConfig.Hitbox.hitRadius + GameConfig.Hitbox.maxCheckDistance) then
		return false, math.huge, nil
	end

	local segments = GameConfig.Hitbox.useSweptDetection and GameConfig.Hitbox.sweptRaycastSegments or 1
	local closestDistance = math.huge
	local hitPoint = nil

	for i = 0, segments do
		local t = i / segments
		local checkPos = oldPos:Lerp(newPos, t)
		local distance = (checkPos - targetPos).Magnitude

		if distance < closestDistance then
			closestDistance = distance
			hitPoint = checkPos
		end

		if distance <= GameConfig.Hitbox.hitRadius then
			return true, distance, checkPos
		end
	end

	return false, closestDistance, hitPoint
end

local function checkProjectileSweptHit(projectile, oldPos, newPos)
	if not projectile or not projectile.active then
		return
	end

	local validPlayers = getValidPlayers()
	if #validPlayers == 0 then
		return
	end

	for _, playerData in validPlayers do
		local roughDistance = (newPos - playerData.rootPart.Position).Magnitude

		if roughDistance <= GameConfig.Hitbox.maxCheckDistance then
			local isHit, distance, hitPoint = sweptSphereCheck(
				projectile, 
				oldPos, 
				newPos, 
				playerData
			)

			if isHit then
				-- Check if player has active dash window for successful dash
				if DashSystem and DashSystem.hasDashWindow and DashSystem.hasDashWindow(playerData.player) then
					local dashSuccess = DashSystem.onBallDashed(playerData.player, projectile)
					if dashSuccess then
						print(string.format("[HitboxSystem] Dash triggered for %s", playerData.player.Name))
						-- Mark player as hit so ball doesn't hit them again, but don't destroy projectile
						-- This allows the ball to pass through the player
						markPlayerHit(projectile, playerData.player)
						-- Don't break - let the projectile continue to check other players
					else
						-- Dash failed, process as normal hit
						markPlayerHit(projectile, playerData.player)
						local throwerPlayer = Players:GetPlayerFromCharacter(projectile.thrower)
						BallHitEvent:Fire(throwerPlayer, playerData.player, projectile)
						projectile.active = false
						break
					end
				else
					-- No dash window, process as normal hit
					markPlayerHit(projectile, playerData.player)
					local throwerPlayer = Players:GetPlayerFromCharacter(projectile.thrower)
					BallHitEvent:Fire(throwerPlayer, playerData.player, projectile)
					projectile.active = false
					break
				end
			end
		end
	end

	if not projectile.active and hitCooldowns[projectile] then
		hitCooldowns[projectile] = nil
	end
end

function HitboxSystem.initialize(throwingSystem, dashSystem)
	if not throwingSystem then
		error("[HitboxSystem] ThrowingSystem required")
		return false
	end

	throwingSystem.registerHitDetection(checkProjectileSweptHit)

	if dashSystem then
		DashSystem = dashSystem
	end

	return true
end

function HitboxSystem.onBallHit(callback)
	return BallHitEvent.Event:Connect(callback)
end

return HitboxSystem