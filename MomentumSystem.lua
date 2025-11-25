local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local PlayerDataUtil = require(Shared.Utils.PlayerData)

local MomentumSystem = {}
local playerData = PlayerDataUtil.createStore("Momentum", {
	momentum = 0,
	lastUpdate = 0,
	roundCarryOverUntil = 0,
})

local function clamp(value, min, max)
	return math.max(min, math.min(max, value))
end

function MomentumSystem.getMomentum(player)
	local data = playerData:get(player)
	if not data then
		return 0
	end

	local currentTime = os.time()
	if currentTime > data.roundCarryOverUntil and data.roundCarryOverUntil > 0 then
		data.momentum = 0
		data.roundCarryOverUntil = 0
	end

	return data.momentum
end

function MomentumSystem.addMomentum(player, amount)
	local data = playerData:get(player)
	if not data then
		return 0
	end

	local oldMomentum = data.momentum
	data.momentum = clamp(
		data.momentum + amount, 
		GameConfig.Momentum.minMomentum, 
		GameConfig.Momentum.maxMomentum
	)
	data.lastUpdate = os.time()

	return data.momentum
end

function MomentumSystem.resetMomentum(player)
	local data = playerData:get(player)
	if not data then
		return 0
	end

	data.momentum = 0
	data.lastUpdate = os.time()
	data.roundCarryOverUntil = 0

	return 0
end

function MomentumSystem.onRoundStart(player)
	local data = playerData:get(player)
	if not data then
		return
	end

	data.roundCarryOverUntil = os.time() + GameConfig.Momentum.roundCarryOverTime
end

function MomentumSystem.onSuccessfulCatch(player)
	return MomentumSystem.addMomentum(player, GameConfig.Momentum.successfulCatchGain)
end

function MomentumSystem.onPerfectDodge(player)
	return MomentumSystem.addMomentum(player, GameConfig.Momentum.perfectDodgeGain)
end

function MomentumSystem.onPlayerHit(player)
	return MomentumSystem.resetMomentum(player)
end

function MomentumSystem.onMissedCatch(player)
	return MomentumSystem.resetMomentum(player)
end

function MomentumSystem.onNormalDodge(player)
	return MomentumSystem.resetMomentum(player)
end

return MomentumSystem