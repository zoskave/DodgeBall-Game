local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local ChargeVFX = {}
local originalEmitterProperties = {}
local isCharging = false
local chargeStartTime = 0

local function lerpNumberSequence(original, alpha)
	local keypoints = {}
	for i, keypoint in ipairs(original.Keypoints) do
		local newValue = 1.0 * (1 - alpha) + keypoint.Value * alpha
		table.insert(keypoints, NumberSequenceKeypoint.new(
			keypoint.Time, newValue, keypoint.Envelope or 0
			))
	end
	return NumberSequence.new(keypoints)
end

local function storeOriginalVFXProperties()
	local player = Players.LocalPlayer
	local character = player.Character

	local heldBall = character:FindFirstChild("HeldBall") or workspace:FindFirstChild("HeldBall")

	originalEmitterProperties = {}
	local emitterCount = 0

	for _, descendant in heldBall:GetDescendants() do
		if descendant:IsA("ParticleEmitter") then
			originalEmitterProperties[descendant] = {
				transparency = descendant.Transparency,
				size = descendant.Size,
				color = descendant.Color,
			}
			emitterCount = emitterCount + 1
		end
	end

	if emitterCount > 0 then
		print(string.format("[ChargeVFX] Stored %d ParticleEmitter properties", emitterCount))
	else
		warn("[ChargeVFX] No ParticleEmitters found in ball - VFX will not work")
		warn("[ChargeVFX] Add ParticleEmitters to your ball template in ServerStorage")
	end
end

local function updateChargeVFX()
	if not isCharging then
		return
	end

	local player = Players.LocalPlayer
	local character = player.Character
	if not character then
		return
	end

	local heldBall = character:FindFirstChild("HeldBall") or workspace:FindFirstChild("HeldBall")
	if not heldBall then
		return
	end

	local elapsedTime = tick() - chargeStartTime
	local chargePercent = math.clamp(elapsedTime / GameConfig.Throwing.maxChargeTime, 0, 1)

	for emitter, originalProps in pairs(originalEmitterProperties) do
		if emitter and emitter.Parent then
			local newTransparency = lerpNumberSequence(originalProps.transparency, chargePercent)
			emitter.Transparency = newTransparency
		end
	end
end

local function resetChargeVFX()
	for emitter, originalProps in pairs(originalEmitterProperties) do
		if emitter and emitter.Parent then
			local invisibleTransparency = lerpNumberSequence(originalProps.transparency, 0)
			emitter.Transparency = invisibleTransparency
		end
	end
end

function ChargeVFX.initialize()
	RunService.RenderStepped:Connect(updateChargeVFX)
	return true
end

function ChargeVFX.startCharging()
	isCharging = true
	chargeStartTime = tick()
end

function ChargeVFX.stopCharging()
	isCharging = false
	resetChargeVFX()
end

function ChargeVFX.onPossessionChanged(hasBall)
	if hasBall then
		task.wait(0.1)
		storeOriginalVFXProperties()
		resetChargeVFX()
	else
		originalEmitterProperties = {}
	end
end

return ChargeVFX