local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

local ChargeIndicator = {}
local indicator = nil
local isCharging = false
local chargeStartTime = 0

local function createIndicator()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "ChargeIndicator"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local chargeBarBg = Instance.new("Frame")
	chargeBarBg.Name = "ChargeBarBackground"
	chargeBarBg.Size = UDim2.new(0, 300, 0, 30)
	chargeBarBg.Position = UDim2.new(0.5, -150, 0.85, 0)
	chargeBarBg.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	chargeBarBg.BorderSizePixel = 2
	chargeBarBg.BorderColor3 = Color3.fromRGB(255, 255, 255)
	chargeBarBg.Visible = false
	chargeBarBg.Parent = screenGui

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(0, 6)
	bgCorner.Parent = chargeBarBg

	local chargeBarFill = Instance.new("Frame")
	chargeBarFill.Name = "ChargeBarFill"
	chargeBarFill.Size = UDim2.new(0, 0, 1, 0)
	chargeBarFill.Position = UDim2.new(0, 0, 0, 0)
	chargeBarFill.BackgroundColor3 = Color3.fromRGB(100, 200, 255)
	chargeBarFill.BorderSizePixel = 0
	chargeBarFill.Parent = chargeBarBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = chargeBarFill

	local chargeText = Instance.new("TextLabel")
	chargeText.Name = "ChargeText"
	chargeText.Size = UDim2.new(1, 0, 1, 0)
	chargeText.BackgroundTransparency = 1
	chargeText.Text = "0%"
	chargeText.TextColor3 = Color3.fromRGB(255, 255, 255)
	chargeText.TextSize = 18
	chargeText.Font = Enum.Font.GothamBold
	chargeText.TextStrokeTransparency = 0.5
	chargeText.Parent = chargeBarBg

	local player = Players.LocalPlayer
	screenGui.Parent = player:WaitForChild("PlayerGui")

	return chargeBarBg
end

local function updateIndicator()
	if not indicator then
		return
	end

	if isCharging then
		indicator.Visible = true

		local elapsedTime = tick() - chargeStartTime
		local currentCharge = math.clamp(elapsedTime / GameConfig.Throwing.maxChargeTime, 0, 1)

		local chargeBarFill = indicator:FindFirstChild("ChargeBarFill")
		local chargeText = indicator:FindFirstChild("ChargeText")

		if chargeBarFill then
			chargeBarFill.Size = UDim2.new(currentCharge, 0, 1, 0)

			if currentCharge >= 1 then
				chargeBarFill.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
			elseif currentCharge >= 0.75 then
				chargeBarFill.BackgroundColor3 = Color3.fromRGB(255, 200, 100)
			elseif currentCharge >= 0.5 then
				chargeBarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 100)
			else
				chargeBarFill.BackgroundColor3 = Color3.fromRGB(100, 200, 255)
			end
		end

		if chargeText then
			chargeText.Text = string.format("%d%%", math.floor(currentCharge * 100))
		end
	else
		indicator.Visible = false
	end
end

function ChargeIndicator.initialize()
	indicator = createIndicator()
	RunService.RenderStepped:Connect(updateIndicator)
	return true
end

function ChargeIndicator.startCharging()
	isCharging = true
	chargeStartTime = tick()
end

function ChargeIndicator.stopCharging()
	isCharging = false
end

return ChargeIndicator