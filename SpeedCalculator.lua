local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)

local SpeedCalculator = {}

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function clamp(value, min, max)
	return math.max(min, math.min(max, value))
end

function SpeedCalculator.getChargeMultiplier(chargePercent)
	chargePercent = clamp(chargePercent or 0, 0, 1)

	return lerp(
		GameConfig.Throwing.minChargeMultiplier,
		GameConfig.Throwing.maxChargeMultiplier,
		chargePercent
	)
end

function SpeedCalculator.getMomentumMultiplier(momentum)
	momentum = clamp(momentum or 0, 0, GameConfig.Momentum.maxMomentum)
	local momentumPercent = momentum / GameConfig.Momentum.maxMomentum

	return lerp(
		GameConfig.Momentum.minMomentumMultiplier,
		GameConfig.Momentum.maxMomentumMultiplier,
		momentumPercent
	)
end

function SpeedCalculator.calculate(chargePercent, momentum)
	local chargeMultiplier = SpeedCalculator.getChargeMultiplier(chargePercent)
	local momentumMultiplier = SpeedCalculator.getMomentumMultiplier(momentum)
	local speed = GameConfig.Throwing.baseSpeed * chargeMultiplier * momentumMultiplier

	return clamp(speed, GameConfig.Throwing.minSpeed, GameConfig.Throwing.maxSpeed)
end

function SpeedCalculator.getBreakdown(chargePercent, momentum)
	local chargeMultiplier = SpeedCalculator.getChargeMultiplier(chargePercent)
	local momentumMultiplier = SpeedCalculator.getMomentumMultiplier(momentum)
	local rawSpeed = GameConfig.Throwing.baseSpeed * chargeMultiplier * momentumMultiplier
	local finalSpeed = clamp(rawSpeed, GameConfig.Throwing.minSpeed, GameConfig.Throwing.maxSpeed)

	return {
		baseSpeed = GameConfig.Throwing.baseSpeed,
		chargePercent = clamp(chargePercent or 0, 0, 1),
		chargeMultiplier = chargeMultiplier,
		momentum = clamp(momentum or 0, 0, GameConfig.Momentum.maxMomentum),
		momentumMultiplier = momentumMultiplier,
		rawSpeed = rawSpeed,
		finalSpeed = finalSpeed,
		cappedByMax = rawSpeed > GameConfig.Throwing.maxSpeed,
		cappedByMin = rawSpeed < GameConfig.Throwing.minSpeed,
	}
end

return SpeedCalculator