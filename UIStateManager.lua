--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Enums = require(ReplicatedStorage.Shared.Enums)
local Types = require(ReplicatedStorage.Shared.Types)
local Packets = require(ReplicatedStorage.Shared.Network.Packets)

local UIStateManager = {}
UIStateManager.__index = UIStateManager


function UIStateManager.new()
	local self = setmetatable({}, UIStateManager)

	self._currentUIState = Enums.UIState.ShowTitle

	print( "Initialized")

	return self
end

function UIStateManager:showTitle()
	print( "Broadcasting: ShowTitle")
	self._currentUIState = Enums.UIState.ShowTitle

	Packets.uiStateChanged.sendToAll({
		uiState = Enums.UIState.ShowTitle,
		playersReady = 0,
		playersNeeded = 0,
		countdownSeconds = 0,
		roundElapsedTime = 0,
		winningTeam = "",
		redAlive = 0,
		blueAlive = 0,
		intermissionSeconds = 0,
	})
end

function UIStateManager:showLobby(playersReady: number, playersNeeded: number)
	print(
		 
		string.format("Broadcasting: ShowLobby (%d/%d ready)", playersReady, playersNeeded)
	)
	self._currentUIState = Enums.UIState.ShowLobby

	Packets.uiStateChanged.sendToAll({
		uiState = Enums.UIState.ShowLobby,
		playersReady = playersReady or 0,
		playersNeeded = playersNeeded or 0,
		countdownSeconds = 0,
		roundElapsedTime = 0,
		winningTeam = "",
		redAlive = 0,
		blueAlive = 0,
		intermissionSeconds = 0,
	})
end

function UIStateManager:showCountdown(secondsRemaining: number)
	print( string.format("Broadcasting: ShowCountdown (%ds)", secondsRemaining))
	self._currentUIState = Enums.UIState.ShowCountdown

	Packets.uiStateChanged.sendToAll({
		uiState = Enums.UIState.ShowCountdown,
		playersReady = 0,
		playersNeeded = 0,
		countdownSeconds = secondsRemaining or 0,
		roundElapsedTime = 0,
		winningTeam = "",
		redAlive = 0,
		blueAlive = 0,
		intermissionSeconds = 0,
	})
end

function UIStateManager:showStartAnimation()
	print( "Broadcasting: ShowStartAnimation (3, 2, 1, GO!)")
	self._currentUIState = Enums.UIState.ShowStartAnimation

	Packets.uiStateChanged.sendToAll({
		uiState = Enums.UIState.ShowStartAnimation,
		playersReady = 0,
		playersNeeded = 0,
		countdownSeconds = 0,
		roundElapsedTime = 0,
		winningTeam = "",
		redAlive = 0,
		blueAlive = 0,
		intermissionSeconds = 0,
	})
end

function UIStateManager:showGameplay()
	print( "Broadcasting: ShowGameplay")
	self._currentUIState = Enums.UIState.ShowGameplay

	Packets.uiStateChanged.sendToAll({
		uiState = Enums.UIState.ShowGameplay,
		playersReady = 0,
		playersNeeded = 0,
		countdownSeconds = 0,
		roundElapsedTime = 0,
		winningTeam = "",
		redAlive = 0,
		blueAlive = 0,
		intermissionSeconds = 0,
	})
end

function UIStateManager:showResults(
	winningTeam: Types.Team, 
	redAlive: number, 
	blueAlive: number
)
	print(
		 
		string.format(
			"Broadcasting: ShowResults (Winner: %s, Red: %d, Blue: %d)",
			winningTeam,
			redAlive,
			blueAlive
		)
	)
	self._currentUIState = Enums.UIState.ShowResults

	Packets.uiStateChanged.sendToAll({
		uiState = Enums.UIState.ShowResults,
		playersReady = 0,
		playersNeeded = 0,
		countdownSeconds = 0,
		roundElapsedTime = 0,
		winningTeam = winningTeam or "",
		redAlive = redAlive or 0,
		blueAlive = blueAlive or 0,
		intermissionSeconds = 0,
	})
end

function UIStateManager:showIntermission(secondsRemaining: number)
	print( string.format("Broadcasting: ShowIntermission (%ds)", secondsRemaining))
	self._currentUIState = Enums.UIState.ShowIntermission

	Packets.uiStateChanged.sendToAll({
		uiState = Enums.UIState.ShowIntermission,
		playersReady = 0,
		playersNeeded = 0,
		countdownSeconds = 0,
		roundElapsedTime = 0,
		winningTeam = "",
		redAlive = 0,
		blueAlive = 0,
		intermissionSeconds = secondsRemaining or 0,
	})
end

function UIStateManager:updateTimer(data: {
	countdownRemaining: number?,
	roundElapsedTime: number?,
	intermissionRemaining: number?
	})
	Packets.timerUpdate.sendToAll({
		countdownRemaining = data.countdownRemaining or 0,
		roundElapsedTime = data.roundElapsedTime or 0,
		intermissionRemaining = data.intermissionRemaining or 0,
	})
end

function UIStateManager:getCurrentUIState(): Types.UIState
	return self._currentUIState
end

return UIStateManager