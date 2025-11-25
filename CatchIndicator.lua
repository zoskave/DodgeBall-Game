local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local CatchIndicator = {}
local indicator = nil

local function createIndicator()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CatchIndicator"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local catchFrame = Instance.new("Frame")
	catchFrame.Name = "CatchFrame"
	catchFrame.Size = UDim2.new(0, 200, 0, 60)
	catchFrame.Position = UDim2.new(0.5, -100, 0.7, 0)
	catchFrame.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
	catchFrame.BackgroundTransparency = 1
	catchFrame.BorderSizePixel = 2
	catchFrame.BorderColor3 = Color3.fromRGB(255, 255, 255)
	catchFrame.Visible = false
	catchFrame.Parent = screenGui

	local frameCorner = Instance.new("UICorner")
	frameCorner.CornerRadius = UDim.new(0, 8)
	frameCorner.Parent = catchFrame

	local catchText = Instance.new("TextLabel")
	catchText.Name = "CatchText"
	catchText.Size = UDim2.new(1, 0, 1, 0)
	catchText.BackgroundTransparency = 1
	catchText.Text = "CATCH WINDOW ACTIVE"
	catchText.TextColor3 = Color3.fromRGB(255, 255, 255)
	catchText.TextSize = 20
	catchText.Font = Enum.Font.GothamBold
	catchText.TextStrokeTransparency = 0.5
	catchText.Parent = catchFrame

	local player = Players.LocalPlayer
	screenGui.Parent = player:WaitForChild("PlayerGui")

	return catchFrame
end

function CatchIndicator.initialize()
	indicator = createIndicator()
	return true
end

function CatchIndicator.show()
	if not indicator then
		return
	end

	indicator.Visible = true
	indicator.BackgroundTransparency = 0.3

	local flashTween = TweenService:Create(
		indicator,
		TweenInfo.new(GameConfig.Catch.windowDuration, Enum.EasingStyle.Linear),
		{BackgroundTransparency = 1}
	)
	flashTween:Play()

	task.delay(GameConfig.Catch.windowDuration, function()
		if indicator then
			indicator.Visible = false
		end
	end)
end

return CatchIndicator