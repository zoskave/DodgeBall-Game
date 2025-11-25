local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Promise = require(ReplicatedStorage.Modules.Promise)
local Janitor = require(ReplicatedStorage.Modules.Janitor)
local Packets = require(ReplicatedStorage.Shared.Network.Packets)
local Config = require(ReplicatedStorage.Shared.Config.RoundConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Enums = require(ReplicatedStorage.Shared.Enums)
local Types = require(ReplicatedStorage.Shared.Types)
local GameManager = require(ServerScriptService.Server.GameplaySystems.Managers.GameManager)

local StateManager = {}
StateManager.__index = StateManager

function StateManager.new(teamManager, playerManager, uiStateManager)
	print( "Creating new StateManager")

	local self = setmetatable({}, StateManager)

	self._currentState = nil
	self._teamManager = teamManager
	self._playerManager = playerManager
	self._uiStateManager = uiStateManager
	self._janitor = Janitor.new()
	self._stateJanitor = Janitor.new()
	self._roundStartTime = 0

	print( "Initialized")

	return self
end

function StateManager:initialize()
	print( "Starting initialization")

	-- Create playerReady listener ONCE - it will check state before acting
	-- ByteNet listeners don't need manual cleanup, they persist for server lifetime
	Packets.playerReady.listen(function(data, player)
		-- Only process if we're in Lobby state
		if self._currentState ~= Enums.RoundState.Lobby then
			return
		end

		print( string.format("%s clicked PLAY", player.Name))
		self._playerManager:setPlayerReady(player, true)
		self:_updateLobbyState()
	end)

	self:_transitionTo(Enums.RoundState.Title)
end

function StateManager:_transitionTo(newState: Types.RoundState)
	if self._currentState == newState then
		print(

			string.format("Already in state: %s, ignoring transition", newState)
		)
		return
	end

	print(

		string.format("Transitioning: %s -> %s", tostring(self._currentState), newState)
	)

	if self._currentState then
		self:_exitCurrentState()
	end

	self._currentState = newState
	self:_enterNewState()
end

function StateManager:_exitCurrentState()
	print( string.format("Exiting state: %s", self._currentState))
	self._stateJanitor:Cleanup()
end

function StateManager:_enterNewState()
	print( string.format("Entering state: %s", self._currentState))

	if self._currentState == Enums.RoundState.Title then
		self:_onTitleEnter()
	elseif self._currentState == Enums.RoundState.Lobby then
		self:_onLobbyEnter()
	elseif self._currentState == Enums.RoundState.Countdown then
		self:_onCountdownEnter()
	elseif self._currentState == Enums.RoundState.StartAnimation then
		self:_onStartAnimationEnter()
	elseif self._currentState == Enums.RoundState.InProgress then
		self:_onInProgressEnter()
	elseif self._currentState == Enums.RoundState.RoundEnd then
		self:_onRoundEndEnter()
	elseif self._currentState == Enums.RoundState.Intermission then
		self:_onIntermissionEnter()
	end
end

function StateManager:_onTitleEnter()
	print( "Showing title screen")
	self._uiStateManager:showTitle()

	local titlePromise = Promise.delay(3)
		:andThen(function()
			print( "Title screen complete, moving to Lobby")
			self:_transitionTo(Enums.RoundState.Lobby)
		end)

	self._stateJanitor:Add(titlePromise, "cancel")
end

function StateManager:_updateLobbyState()
	local readyCount = self._playerManager:getReadyPlayerCount()
	self._uiStateManager:showLobby(readyCount, Config.MinPlayers)

	print( string.format("Ready players: %d/%d", readyCount, Config.MinPlayers))

	if readyCount >= Config.MinPlayers then
		print( "Enough players ready, starting countdown")
		self:_transitionTo(Enums.RoundState.Countdown)
	end
end

function StateManager:_onLobbyEnter()
	print( "Players in lobby, waiting for ready")

	self._playerManager:clearAllReady()
	self:_updateLobbyState()
end

function StateManager:_onCountdownEnter()
	print(

		string.format("Starting %d second countdown", Config.CountdownDuration)
	)

	local timeRemaining = Config.CountdownDuration
	self._uiStateManager:showCountdown(timeRemaining)

	local lastSecond = math.ceil(timeRemaining)

	local timerConnection = RunService.Heartbeat:Connect(function(deltaTime)
		timeRemaining = timeRemaining - deltaTime

		if timeRemaining <= 0 then
			return
		end

		local secondsLeft = math.ceil(timeRemaining)

		if secondsLeft ~= lastSecond then
			print( string.format("%d seconds remaining", secondsLeft))
			lastSecond = secondsLeft
		end

		self._uiStateManager:updateTimer({ countdownRemaining = secondsLeft })
	end)

	self._stateJanitor:Add(timerConnection, "Disconnect")

	local countdownPromise = Promise.delay(Config.CountdownDuration)
		:andThen(function()
			local playerCount = #Players:GetPlayers()
			print( string.format("Countdown finished! Players: %d", playerCount))

			if playerCount >= Config.MinPlayers then
				-- Assign teams and teleport players BEFORE the 3-2-1 animation
				print( "Assigning teams and teleporting players to spawns")
				self._teamManager:assignTeams()
				self:_teleportPlayersToRound()

				-- Now play the 3-2-1 animation from their spawn points
				self:_transitionTo(Enums.RoundState.StartAnimation)
			else
				print( "Not enough players, returning to lobby")
				self:_transitionTo(Enums.RoundState.Lobby)
			end
		end)

	self._stateJanitor:Add(countdownPromise, "cancel")
end

function StateManager:_onStartAnimationEnter()
	print(

		string.format(
			"Playing %d second start animation (3, 2, 1, GO!)", 
			Config.StartAnimationDuration
		)
	)
	self._uiStateManager:showStartAnimation()

	local animationPromise = Promise.delay(Config.StartAnimationDuration)
		:andThen(function()
			print( "Animation complete, starting round")
			self:_transitionTo(Enums.RoundState.InProgress)
		end)

	self._stateJanitor:Add(animationPromise, "cancel")
end

function StateManager:_onInProgressEnter()
	print( "Round started! Players already at spawns, starting gameplay")

	self._roundStartTime = os.clock()
	self._uiStateManager:showGameplay()

	-- Spawn balls for all players
	local pickupSystem = GameManager.getPickupSystem()
	if pickupSystem then
		local activePlayers = Players:GetPlayers()
		pickupSystem.spawnBallsForPlayers(activePlayers)
	else
		warn( "PickupSystem not available - balls not spawned")
	end

	local timerConnection = RunService.Heartbeat:Connect(function()
		local elapsedTime = math.floor(os.clock() - self._roundStartTime)
		self._uiStateManager:updateTimer({ roundElapsedTime = elapsedTime })
	end)

	self._stateJanitor:Add(timerConnection, "Disconnect")

	local winCheckConnection = RunService.Heartbeat:Connect(function()
		local winningTeam = self._teamManager:checkWinCondition()
		if winningTeam then
			print( string.format("Win condition met! Winning team: %s", winningTeam))
			self:_transitionTo(Enums.RoundState.RoundEnd)
		end
	end)

	self._stateJanitor:Add(winCheckConnection, "Disconnect")
end

function StateManager:_teleportPlayersToRound()
	print( "Teleporting players to their team's half")

	for _, player in Players:GetPlayers() do
		local team = self._playerManager:getPlayerTeam(player)
		local character = player.Character

		if not character then
			warn( string.format("Could not find Character for %s", player.Name))
			continue
		end

		local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChild("Humanoid")

		if not humanoidRootPart or not humanoid then
			warn(

				string.format("Could not find HumanoidRootPart or Humanoid for %s", player.Name)
			)
			continue
		end

		local spawnLocation = self:_getSpawnLocationForTeam(team)
		if not spawnLocation then
			warn( string.format("Player %s has invalid team: %s", player.Name, team))
			continue
		end

		humanoidRootPart.CFrame = spawnLocation.CFrame + Vector3.new(
			math.random(-Config.SpawnRandomRadius, Config.SpawnRandomRadius),
			Config.SpawnHeightOffset,
			math.random(-Config.SpawnRandomRadius, Config.SpawnRandomRadius)
		)

		humanoid.WalkSpeed = 0

		-- Apply VFX immediately, not in spawn
		self:_applySpawnVFX(character, humanoidRootPart)

		-- Schedule walkspeed restoration with character reference check
		task.delay(3, function()
			if character and character.Parent and humanoid and humanoid.Health > 0 then
				humanoid.WalkSpeed = GameConfig.Movement.normalWalkSpeed
			end
		end)

		print(

			string.format("Teleported %s (%s team) to their half", player.Name, team)
		)

		-- Small yield between players to prevent server spike
		task.wait()
	end
end

function StateManager:_applySpawnVFX(character, humanoidRootPart)
	-- Apply highlight with gradual fade-in, hold, then fade-out
	local spawnHighlight = ServerStorage:FindFirstChild("SpawnHighlight")
	if spawnHighlight then
		local highlight = spawnHighlight:Clone()
		highlight.Adornee = character
		highlight.FillTransparency = 1  -- Start invisible
		highlight.Parent = character

		-- Fade IN: 1 -> 0 over 0.5 seconds
		local fadeIn = TweenService:Create(
			highlight, 
			TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{FillTransparency = 0}
		)
		fadeIn:Play()

		-- Wait 2 seconds after fade-in completes, then fade OUT: 0 -> 1 over 3 seconds
		task.delay(2.5, function()  -- 0.5s fade-in + 2s hold
			if highlight and highlight.Parent then
				local fadeOut = TweenService:Create(
					highlight, 
					TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
					{FillTransparency = 1}
				)
				fadeOut:Play()
			end
		end)

		-- Remove highlight after full duration (0.5s fade-in + 2s hold + 3s fade-out)
		Debris:AddItem(highlight, 5.5)
	end

	-- Apply particle VFX
	local spawnVFX = ServerStorage:FindFirstChild("SpawnVFX")
	if not spawnVFX then
		return
	end

	local vfxPart = spawnVFX:Clone()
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

	-- Small delay before enabling for gradual appearance (syncs with highlight fade-in)
	task.wait(0.2)

	-- Enable emitters for continuous emission
	for _, emitter in emitters do
		emitter.Enabled = true
	end

	-- Disable after 3 seconds of emission (3s + 0.2s startup = 3.2s total)
	task.delay(3, function()
		for _, emitter in emitters do
			if emitter and emitter.Parent then
				emitter.Enabled = false
			end
		end
	end)

	-- Keep vfxPart alive for startup + emission + particle lifetime (0.2s + 3s + ~3s)
	Debris:AddItem(vfxPart, 6.5)
end

function StateManager:_getSpawnLocationForTeam(team: Types.Team)
	if team == Enums.Team.Red then
		return Config.RedSpawn
	elseif team == Enums.Team.Blue then
		return Config.BlueSpawn
	end
	return nil
end

function StateManager:_onRoundEndEnter()
	local duration = math.floor(os.clock() - self._roundStartTime)
	local result = self._teamManager:getRoundResult(duration)

	print(

		string.format("Round finished! Duration: %ds, Winner: %s", duration, result.winningTeam)
	)
	print(

		string.format(
			"Red Team Alive: %d, Blue Team Alive: %d",
			result.redTeamAlive,
			result.blueTeamAlive
		)
	)

	self._uiStateManager:showResults(
		result.winningTeam,
		result.redTeamAlive,
		result.blueTeamAlive
	)

	local resultPromise = Promise.delay(Config.ResultsDisplayDuration)
		:andThen(function()
			print(

				string.format(
					"Results displayed for %ds, moving to intermission",
					Config.ResultsDisplayDuration
				)
			)
			self:_transitionTo(Enums.RoundState.Intermission)
		end)

	self._stateJanitor:Add(resultPromise, "cancel")
end

function StateManager:_onIntermissionEnter()
	print(

		string.format("Starting %d second intermission", Config.IntermissionDuration)
	)
	print( "Resetting teams and respawning players")

	self._teamManager:reset()

	for _, player in Players:GetPlayers() do
		self._playerManager:respawnPlayer(player)
	end

	local timeRemaining = Config.IntermissionDuration
	self._uiStateManager:showIntermission(timeRemaining)

	local lastSecond = math.ceil(timeRemaining)

	local timerConnection = RunService.Heartbeat:Connect(function(deltaTime)
		timeRemaining = timeRemaining - deltaTime

		if timeRemaining <= 0 then
			return
		end

		local secondsLeft = math.ceil(timeRemaining)

		if secondsLeft ~= lastSecond then
			print( string.format("%d seconds until lobby", secondsLeft))
			lastSecond = secondsLeft
		end

		self._uiStateManager:updateTimer({ intermissionRemaining = secondsLeft })
	end)

	self._stateJanitor:Add(timerConnection, "Disconnect")

	local intermissionPromise = Promise.delay(Config.IntermissionDuration)

	intermissionPromise:andThen(function()
		print( "Intermission complete, going back to Lobby")
		self:_transitionTo(Enums.RoundState.Lobby)
	end):catch(function(err)
		warn( string.format("Intermission promise error: %s", tostring(err)))
	end)

	self._stateJanitor:Add(intermissionPromise, "cancel")
end

function StateManager:getCurrentState(): Types.RoundState
	return self._currentState
end

function StateManager:destroy()
	print( "Destroying state manager")
	self._janitor:Destroy()
	self._stateJanitor:Destroy()
end

return StateManager