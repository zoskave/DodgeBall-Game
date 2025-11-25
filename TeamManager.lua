--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.RoundConfig)
local Enums = require(ReplicatedStorage.Shared.Enums)
local Types = require(ReplicatedStorage.Shared.Types)

local TeamManager = {}
TeamManager.__index = TeamManager

function TeamManager.new(playerManager)
	local self = setmetatable({}, TeamManager)

	self._playerManager = playerManager
	self._teamAssignments = {}

	print( "Initialized")

	return self
end

function TeamManager:assignTeams()
	local activePlayers = Players:GetPlayers()
	print( string.format("Assigning teams for %d players", #activePlayers))

	local shuffled = self:_shufflePlayers(activePlayers)

	local redTeam = {}
	local blueTeam = {}

	for i, player in shuffled do
		if i % 2 == 1 then
			table.insert(redTeam, player)
		else
			table.insert(blueTeam, player)
		end
	end

	print( string.format("Red Team (%d players):", #redTeam))
	for _, player in redTeam do
		self._teamAssignments[player] = Enums.Team.Red
		self._playerManager:setupPlayer(player, Enums.Team.Red)
		print(string.format("  - %s", player.Name))
	end

	print( string.format("Blue Team (%d players):", #blueTeam))
	for _, player in blueTeam do
		self._teamAssignments[player] = Enums.Team.Blue
		self._playerManager:setupPlayer(player, Enums.Team.Blue)
		print(string.format("  - %s", player.Name))
	end
end

function TeamManager:_shufflePlayers(players)
	local shuffled = table.clone(players)

	for i = #shuffled, 2, -1 do
		local j = math.random(1, i)
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end

	return shuffled
end

function TeamManager:checkWinCondition(): Types.Team?
	local redAlive = self._playerManager:getAlivePlayersOnTeam(Enums.Team.Red)
	local blueAlive = self._playerManager:getAlivePlayersOnTeam(Enums.Team.Blue)

	if redAlive == 0 and blueAlive > 0 then
		return Enums.Team.Blue
	end

	if blueAlive == 0 and redAlive > 0 then
		return Enums.Team.Red
	end

	return nil
end

function TeamManager:getRoundResult(duration: number): Types.RoundResult
	local winningTeam = self:checkWinCondition() or Enums.Team.None

	return {
		winningTeam = winningTeam,
		redTeamAlive = self._playerManager:getAlivePlayersOnTeam(Enums.Team.Red),
		blueTeamAlive = self._playerManager:getAlivePlayersOnTeam(Enums.Team.Blue),
		duration = duration,
	}
end

function TeamManager:reset()
	print( "Resetting team assignments")
	self._teamAssignments = {}
end

return TeamManager