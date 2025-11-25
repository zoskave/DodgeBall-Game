local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")

local CollisionManager = {}

local PLAYER_GROUP = "Players"
local PROJECTILE_GROUP = "Projectiles"

local initialized = false

local function onDescendantAdded(descendant)
	if descendant:IsA("BasePart") then
		descendant.CollisionGroup = PLAYER_GROUP
	end
end

local function onCharacterAdded(character)
	for _, descendant in character:GetDescendants() do
		onDescendantAdded(descendant)
	end
	character.DescendantAdded:Connect(onDescendantAdded)
end

function CollisionManager.initialize()
	if initialized then
		return true
	end

	PhysicsService:RegisterCollisionGroup(PLAYER_GROUP)
	PhysicsService:RegisterCollisionGroup(PROJECTILE_GROUP)

	PhysicsService:CollisionGroupSetCollidable(PLAYER_GROUP, PROJECTILE_GROUP, false)

	for _, player in Players:GetPlayers() do
		if player.Character then
			onCharacterAdded(player.Character)
		end
		player.CharacterAdded:Connect(onCharacterAdded)
	end

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(onCharacterAdded)
	end)

	initialized = true
	print("[CollisionManager] Initialized - Players and Projectiles will not collide")

	return true
end

function CollisionManager.setProjectile(part)
	if part and part:IsA("BasePart") then
		part.CollisionGroup = PROJECTILE_GROUP
	end
end

function CollisionManager.setPlayer(part)
	if part and part:IsA("BasePart") then
		part.CollisionGroup = PLAYER_GROUP
	end
end

return CollisionManager