--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Modules.Janitor)
local PlayerManager = require(script.PlayerManager)
local TeamManager = require(script.TeamManager)
local UIStateManager = require(script.UIStateManager)
local StateManager = require(script.StateManager)

local RoundSystem = {}
RoundSystem.__index = RoundSystem

function RoundSystem.new()
	local self = setmetatable({}, RoundSystem)

	self._janitor = Janitor.new()

	self._playerManager = PlayerManager.new()
	self._teamManager = TeamManager.new(self._playerManager)
	self._uiStateManager = UIStateManager.new()
	self._stateManager = StateManager.new(
		self._teamManager,
		self._playerManager,
		self._uiStateManager
	)

	return self
end

function RoundSystem:start()
	self._playerManager:initialize()
	self._stateManager:initialize()
end

function RoundSystem:getPlayerManager()
	return self._playerManager
end

function RoundSystem:getTeamManager()
	return self._teamManager
end

function RoundSystem:getStateManager()
	return self._stateManager
end

function RoundSystem:getUIStateManager()
	return self._uiStateManager
end

function RoundSystem:destroy()
	self._janitor:Destroy()
	self._stateManager:destroy()
	self._playerManager:destroy()
end

return RoundSystem