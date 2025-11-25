local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")

local Janitor = require(ReplicatedStorage.Modules.Janitor)
local Config = require(ReplicatedStorage.Shared.Config.RoundConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local Enums = require(ReplicatedStorage.Shared.Enums)
local Packets = require(ReplicatedStorage.Shared.Network.Packets)

local PlayerManager = {}
PlayerManager.__index = PlayerManager

local function applyDeathVFX(character)
	if not character or not character.Parent then
		return
	end

	-- Apply highlight immediately
	local deathHighlight = ServerStorage:FindFirstChild("DeathHighlight")
	if deathHighlight then
		local highlight = deathHighlight:Clone()
		highlight.Adornee = character
		highlight.Parent = character
		Debris:AddItem(highlight, 3)
	end

	-- Apply particle VFX
	local deathVFX = ServerStorage:FindFirstChild("DeathVFX")
	if not deathVFX then
		return
	end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then
		return
	end

	local vfxPart = deathVFX:Clone()
	vfxPart.Anchored = false
	vfxPart.CanCollide = false
	vfxPart.Transparency = 1
	vfxPart.CFrame = CFrame.new(humanoidRootPart.Position + Vector3.new(0, -1, 0))
	vfxPart.Parent = workspace

	-- Weld VFX part to character so it follows the player
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = humanoidRootPart
	weld.Part1 = vfxPart
	weld.Parent = vfxPart

	-- Critical: Yield to ensure replication
	task.wait()

	-- Collect all emitters
	local emitters = {}
	for _, descendant in vfxPart:GetDescendants() do
		if descendant:IsA("ParticleEmitter") then
			table.insert(emitters, descendant)
		elseif descendant:IsA("Attachment") then
			for _, child in descendant:GetChildren() do
				if child:IsA("ParticleEmitter") then
					table.insert(emitters, child)
				end
			end
		end
	end

	-- Enable emitters for continuous emission
	for _, emitter in emitters do
		emitter.Enabled = true
	end

	-- Disable after 1 second
	task.delay(1, function()
		for _, emitter in emitters do
			if emitter and emitter.Parent then
				emitter.Enabled = false
			end
		end
	end)

	-- Keep vfxPart alive for emission duration + particle lifetime
	Debris:AddItem(vfxPart, 4)
end

function PlayerManager.new()
	local self = setmetatable({}, PlayerManager)

	self._janitor = Janitor.new()
	self._playerData = {}

	print( "Initialized")

	return self
end

function PlayerManager:initialize()
	print( "Setting up player connections")

	self._janitor:Add(
		Players.PlayerRemoving:Connect(function(player)
			self:_handlePlayerLeaving(player)
		end),
		"Disconnect"
	)
end

function PlayerManager:setupPlayer(player, team: Types.Team)
	if not player or not player.Parent then
		error(string.format("%s Invalid player: %s",  tostring(player)))
	end

	print( string.format("Setting up %s on team %s", player.Name, team))

	self._playerData[player] = {
		health = Config.PlayerHealth,
		team = team,
		isAlive = true,
		eliminations = 0,
		isReady = false,
	}

	Packets.teamAssigned.sendTo({ team = team }, player)
	Packets.healthUpdated.sendTo(
		{ health = Config.PlayerHealth, maxHealth = Config.PlayerHealth },
		player
	)

	print(

		string.format(
			"%s setup complete - Health: %d, Team: %s", 
			player.Name, 
			Config.PlayerHealth, 
			team
		)
	)
end

function PlayerManager:damagePlayer(victim, attacker)
	if not self:isPlayerAlive(victim) then
		print( string.format("%s is already eliminated", victim.Name))
		return
	end

	local data = self._playerData[victim]
	if not data then
		error(string.format("%s No data found for player: %s",  victim.Name))
	end

	data.health = data.health - 1

	print(

		string.format("%s took damage! Health: %d/%d", victim.Name, data.health, Config.PlayerHealth)
	)

	Packets.healthUpdated.sendTo(
		{ health = data.health, maxHealth = Config.PlayerHealth },
		victim
	)

	Packets.playerHit.sendTo({}, victim)

	if victim.Character then
		applyDeathVFX(victim.Character)
	end

	if data.health <= 0 then
		print( string.format("%s health reached 0, eliminating", victim.Name))
		self:_eliminatePlayer(victim, attacker)
	end
end

function PlayerManager:_eliminatePlayer(victim, attacker)
	local data = self._playerData[victim]
	if not data then
		return
	end

	data.isAlive = false

	if attacker and self._playerData[attacker] then
		self._playerData[attacker].eliminations += 1
		print(

			string.format(
				"%s eliminated by %s! Attacker eliminations: %d",
				victim.Name,
				attacker.Name,
				self._playerData[attacker].eliminations
			)
		)
	else
		print( string.format("%s eliminated", victim.Name))
	end

	-- Wait 1 second before teleporting to spectator
	task.delay(1, function()
		self:_teleportToSpectator(victim)
	end)

	local remainingPlayers = self:getAlivePlayerCount()
	print( string.format("Remaining alive players: %d", remainingPlayers))

	Packets.playerEliminated.sendToAll({
		victimName = victim.Name,
		attackerName = attacker and attacker.Name or "Unknown",
		remainingPlayers = remainingPlayers,
	})
end

function PlayerManager:_teleportToSpectator(player)
	print( string.format("Teleporting %s to Lobby (spectating)", player.Name))

	local character = player.Character
	if not character then
		warn( string.format("Could not find character for %s", player.Name))
		return
	end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then
		warn( string.format("Could not find HumanoidRootPart for %s", player.Name))
		return
	end

	humanoidRootPart.CFrame = Config.LobbySpawn.CFrame 
		+ Vector3.new(0, Config.SpawnHeightOffset, 0)
	print( string.format("%s sent to Lobby for spectating", player.Name))
end

function PlayerManager:respawnPlayer(player)
	local data = self._playerData[player]
	if not data then
		print( string.format("No data found for %s, skipping respawn", player.Name))
		return
	end

	print( string.format("Respawning %s at SpawnLocation", player.Name))

	data.health = Config.PlayerHealth
	data.isAlive = true

	local character = player.Character
	if not character then
		warn( string.format("Could not find Character for %s", player.Name))
		return
	end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then
		warn( string.format("Could not find HumanoidRootPart for %s", player.Name))
		return
	end

	humanoidRootPart.CFrame = Config.LobbySpawn.CFrame 
		+ Vector3.new(0, Config.SpawnHeightOffset, 0)

	print( string.format("%s respawned successfully", player.Name))
end

function PlayerManager:isPlayerAlive(player): boolean
	local data = self._playerData[player]
	return data and data.isAlive or false
end

function PlayerManager:getPlayerTeam(player): Types.Team
	local data = self._playerData[player]
	return data and data.team or Enums.Team.None
end

function PlayerManager:getAlivePlayerCount(): number
	local count = 0
	for _, data in self._playerData do
		if data.isAlive then
			count += 1
		end
	end
	return count
end

function PlayerManager:getAlivePlayersOnTeam(team: Types.Team): number
	local count = 0
	for _, data in self._playerData do
		if data.isAlive and data.team == team then
			count += 1
		end
	end
	return count
end

function PlayerManager:_handlePlayerLeaving(player)
	print( string.format("%s is leaving, cleaning up data", player.Name))
	self._playerData[player] = nil
end

function PlayerManager:reset()
	print( "Resetting all player data")
	self._playerData = {}
end

function PlayerManager:setPlayerReady(player, ready: boolean)
	local data = self._playerData[player]
	if data then
		data.isReady = ready
		print( string.format("%s ready status: %s", player.Name, tostring(ready)))
	else
		self._playerData[player] = {
			health = Config.PlayerHealth,
			team = Enums.Team.None,
			isAlive = false,
			eliminations = 0,
			isReady = ready,
		}
		print( string.format("Created data for %s, ready: %s", player.Name, tostring(ready)))
	end
end

function PlayerManager:getReadyPlayerCount(): number
	local count = 0
	for _, data in self._playerData do
		if data.isReady then
			count += 1
		end
	end
	return count
end

function PlayerManager:clearAllReady()
	print( "Clearing all ready states")
	for _, data in self._playerData do
		data.isReady = false
	end
end

function PlayerManager:destroy()
	print( "Destroying player manager")
	self._janitor:Destroy()
	self._playerData = {}
end

return PlayerManager