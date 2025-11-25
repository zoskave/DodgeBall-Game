local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local DashIndicator = {}

local screenGui = nil
local dodgeFrame = nil
local progressBar = nil
local statusText = nil
local cooldownFrame = nil
local cooldownText = nil

local isWindowActive = false
local windowStartTime = 0
local lastDodgeTime = 0

local function createIndicator()
	local player = Players.LocalPlayer

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DodgeIndicator"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	dodgeFrame = Instance.new("Frame")
	dodgeFrame.Name = "DodgeFrame"
	dodgeFrame.Size = UDim2.new(0, 180, 0, 50)
	dodgeFrame.Position = UDim2.new(0.5, -90, 0.75, 0)
	dodgeFrame.BackgroundColor3 = Color3.fromRGB(60, 120, 200)
	dodgeFrame.BackgroundTransparency = 0.2
	dodgeFrame.BorderSizePixel = 0
	dodgeFrame.Visible = false
	dodgeFrame.Parent = screenGui

	local frameCorner = Instance.new("UICorner")
	frameCorner.CornerRadius = UDim.new(0, 8)
	frameCorner.Parent = dodgeFrame

	local frameStroke = Instance.new("UIStroke")
	frameStroke.Color = Color3.fromRGB(255, 255, 255)
	frameStroke.Thickness = 2
	frameStroke.Parent = dodgeFrame

	statusText = Instance.new("TextLabel")
	statusText.Name = "StatusText"
	statusText.Size = UDim2.new(1, 0, 0.6, 0)
	statusText.Position = UDim2.new(0, 0, 0, 0)
	statusText.BackgroundTransparency = 1
	statusText.Text = "DODGE READY"
	statusText.TextColor3 = Color3.fromRGB(255, 255, 255)
	statusText.TextSize = 18
	statusText.Font = Enum.Font.GothamBold
	statusText.TextStrokeTransparency = 0.5
	statusText.Parent = dodgeFrame

	local progressBg = Instance.new("Frame")
	progressBg.Name = "ProgressBackground"
	progressBg.Size = UDim2.new(0.9, 0, 0.15, 0)
	progressBg.Position = UDim2.new(0.05, 0, 0.7, 0)
	progressBg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	progressBg.BorderSizePixel = 0
	progressBg.Parent = dodgeFrame

	local progressCorner = Instance.new("UICorner")
	progressCorner.CornerRadius = UDim.new(0.5, 0)
	progressCorner.Parent = progressBg

	progressBar = Instance.new("Frame")
	progressBar.Name = "ProgressFill"
	progressBar.Size = UDim2.new(1, 0, 1, 0)
	progressBar.Position = UDim2.new(0, 0, 0, 0)
	progressBar.BackgroundColor3 = Color3.fromRGB(100, 200, 255)
	progressBar.BorderSizePixel = 0
	progressBar.Parent = progressBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = progressBar

	cooldownFrame = Instance.new("Frame")
	cooldownFrame.Name = "CooldownFrame"
	cooldownFrame.Size = UDim2.new(0, 60, 0, 24)
	cooldownFrame.Position = UDim2.new(0.5, -30, 0.75, 55)
	cooldownFrame.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
	cooldownFrame.BackgroundTransparency = 0.3
	cooldownFrame.BorderSizePixel = 0
	cooldownFrame.Visible = false
	cooldownFrame.Parent = screenGui

	local cooldownCorner = Instance.new("UICorner")
	cooldownCorner.CornerRadius = UDim.new(0, 6)
	cooldownCorner.Parent = cooldownFrame

	cooldownText = Instance.new("TextLabel")
	cooldownText.Name = "CooldownText"
	cooldownText.Size = UDim2.new(1, 0, 1, 0)
	cooldownText.BackgroundTransparency = 1
	cooldownText.Text = "0.0s"
	cooldownText.TextColor3 = Color3.fromRGB(200, 200, 200)
	cooldownText.TextSize = 14
	cooldownText.Font = Enum.Font.GothamMedium
	cooldownText.Parent = cooldownFrame

	screenGui.Parent = player:WaitForChild("PlayerGui")
end

local function updateIndicator()
	if not dodgeFrame then
		return
	end

	local currentTime = tick()
	local cooldownRemaining = math.max(0, GameConfig.Dodge.cooldown - (currentTime - lastDodgeTime))

	if isWindowActive then
		local elapsed = currentTime - windowStartTime
		local remaining = math.max(0, GameConfig.Dodge.windowDuration - elapsed)
		local progress = remaining / GameConfig.Dodge.windowDuration

		if remaining <= 0 then
			isWindowActive = false
			dodgeFrame.Visible = false
			return
		end

		dodgeFrame.Visible = true
		progressBar.Size = UDim2.new(progress, 0, 1, 0)

		if progress > 0.5 then
			progressBar.BackgroundColor3 = Color3.fromRGB(100, 200, 255)
		elseif progress > 0.25 then
			progressBar.BackgroundColor3 = Color3.fromRGB(255, 200, 100)
		else
			progressBar.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
		end
	else
		dodgeFrame.Visible = false
	end

	if cooldownRemaining > 0 and not isWindowActive then
		cooldownFrame.Visible = true
		cooldownText.Text = string.format("%.1fs", cooldownRemaining)
	else
		cooldownFrame.Visible = false
	end
end

function DashIndicator.initialize()
	createIndicator()
	RunService.RenderStepped:Connect(updateIndicator)
	return true
end

function DashIndicator.show()
	if not dodgeFrame then
		return
	end

	isWindowActive = true
	windowStartTime = tick()
	lastDodgeTime = tick()

	dodgeFrame.Visible = true
	dodgeFrame.BackgroundTransparency = 0.2
	statusText.Text = "DODGE READY"
	progressBar.Size = UDim2.new(1, 0, 1, 0)
	progressBar.BackgroundColor3 = Color3.fromRGB(100, 200, 255)

	local flashTween = TweenService:Create(
		dodgeFrame,
		TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{BackgroundColor3 = Color3.fromRGB(100, 180, 255)}
	)
	flashTween:Play()

	task.delay(0.1, function()
		if dodgeFrame then
			TweenService:Create(
				dodgeFrame,
				TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{BackgroundColor3 = Color3.fromRGB(60, 120, 200)}
			):Play()
		end
	end)
end

function DashIndicator.showSuccess()
	if not dodgeFrame then
		return
	end

	isWindowActive = false
	dodgeFrame.Visible = true
	statusText.Text = "DODGED!"
	dodgeFrame.BackgroundColor3 = Color3.fromRGB(50, 200, 100)

	local successTween = TweenService:Create(
		dodgeFrame,
		TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{Size = UDim2.new(0, 200, 0, 55)}
	)
	successTween:Play()

	task.delay(0.8, function()
		if dodgeFrame then
			local hideTween = TweenService:Create(
				dodgeFrame,
				TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{BackgroundTransparency = 1}
			)
			hideTween:Play()
			hideTween.Completed:Wait()
			dodgeFrame.Visible = false
			dodgeFrame.Size = UDim2.new(0, 180, 0, 50)
			dodgeFrame.BackgroundTransparency = 0.2
			dodgeFrame.BackgroundColor3 = Color3.fromRGB(60, 120, 200)
		end
	end)
end

function DashIndicator.hide()
	isWindowActive = false
	if dodgeFrame then
		dodgeFrame.Visible = false
	end
end

return DashIndicator