local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)

local AimIndicator = {}
local indicator = nil
local hasBall = false

local function createIndicator()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AimAssistIndicator"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.Size = UDim2.new(0, 40, 0, 40)
	crosshair.Position = UDim2.new(0.5, -20, 0.5, -20)
	crosshair.BackgroundTransparency = 1
	crosshair.Parent = screenGui

	local centerDot = Instance.new("Frame")
	centerDot.Size = UDim2.new(0, 6, 0, 6)
	centerDot.Position = UDim2.new(0.5, -3, 0.5, -3)
	centerDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	centerDot.BorderSizePixel = 0
	centerDot.Parent = crosshair

	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = centerDot

	local lockIndicator = Instance.new("ImageLabel")
	lockIndicator.Name = "LockIndicator"
	lockIndicator.Size = UDim2.new(0, 60, 0, 60)
	lockIndicator.Position = UDim2.new(0.5, -30, 0.5, -30)
	lockIndicator.BackgroundTransparency = 1
	lockIndicator.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	lockIndicator.ImageTransparency = 1
	lockIndicator.Parent = crosshair

	local lockText = Instance.new("TextLabel")
	lockText.Name = "LockText"
	lockText.Size = UDim2.new(0, 100, 0, 20)
	lockText.Position = UDim2.new(0.5, -50, 1, 10)
	lockText.BackgroundTransparency = 1
	lockText.Text = ""
	lockText.TextColor3 = Color3.fromRGB(255, 100, 100)
	lockText.TextSize = 14
	lockText.Font = Enum.Font.GothamBold
	lockText.TextTransparency = 1
	lockText.Parent = crosshair

	local player = Players.LocalPlayer
	screenGui.Parent = player:WaitForChild("PlayerGui")

	return crosshair
end

local function getMouseTarget()
	local player = Players.LocalPlayer
	local mouse = player:GetMouse()
	if not mouse then
		return nil
	end

	local mouseRay = workspace.CurrentCamera:ScreenPointToRay(mouse.X, mouse.Y)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = {player.Character}
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude

	local result = workspace:Raycast(mouseRay.Origin, mouseRay.Direction * 1000, raycastParams)
	if result then
		return result.Position
	end

	return mouseRay.Origin + mouseRay.Direction * 500
end

local function updateAimAssist()
	if not indicator or not hasBall then
		if indicator then
			local lockIndicator = indicator:FindFirstChild("LockIndicator")
			local lockText = indicator:FindFirstChild("LockText")
			if lockIndicator then lockIndicator.ImageTransparency = 1 end
			if lockText then lockText.TextTransparency = 1 end
		end
		return
	end

	local player = Players.LocalPlayer
	local character = player.Character
	if not character then
		return
	end

	local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoidRootPart then
		return
	end

	local mouseTarget = getMouseTarget()
	if not mouseTarget then
		return
	end

	local origin = humanoidRootPart.Position + Vector3.new(1.5, 0, 0.5)
	local mouseDirection = (mouseTarget - origin).Unit

	local bestTarget = nil
	local bestScore = -math.huge
	local aimAssist = GameConfig.AimAssist

	for _, otherPlayer in Players:GetPlayers() do
		if otherPlayer ~= player and otherPlayer.Character then
			local otherRoot = otherPlayer.Character:FindFirstChild("HumanoidRootPart")
			local otherHumanoid = otherPlayer.Character:FindFirstChild("Humanoid")

			if otherRoot and otherHumanoid and otherHumanoid.Health > 0 then
				local distance = (otherRoot.Position - origin).Magnitude

				if distance <= aimAssist.range and distance > 5 then
					local directionToTarget = (otherRoot.Position - origin).Unit
					local dotProduct = mouseDirection:Dot(directionToTarget)
					local angle = math.deg(math.acos(math.clamp(dotProduct, -1, 1)))

					if angle <= aimAssist.angle then
						local angleScore = 1 - (angle / aimAssist.angle)
						local distanceScore = 1 - (distance / aimAssist.range)
						local totalScore = angleScore * 0.7 + distanceScore * 0.3

						if totalScore > bestScore then
							bestScore = totalScore
							bestTarget = otherRoot
						end
					end
				end
			end
		end
	end

	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("Humanoid") and descendant.Health > 0 then
			local dummyCharacter = descendant.Parent
			if dummyCharacter and dummyCharacter ~= character then
				local dummyRoot = dummyCharacter:FindFirstChild("HumanoidRootPart")
				if dummyRoot then
					local distance = (dummyRoot.Position - origin).Magnitude

					if distance <= aimAssist.range and distance > 5 then
						local directionToTarget = (dummyRoot.Position - origin).Unit
						local dotProduct = mouseDirection:Dot(directionToTarget)
						local angle = math.deg(math.acos(math.clamp(dotProduct, -1, 1)))

						if angle <= aimAssist.angle then
							local angleScore = 1 - (angle / aimAssist.angle)
							local distanceScore = 1 - (distance / aimAssist.range)
							local totalScore = angleScore * 0.7 + distanceScore * 0.3

							if totalScore > bestScore then
								bestScore = totalScore
								bestTarget = dummyRoot
							end
						end
					end
				end
			end
		end
	end

	local lockIndicator = indicator:FindFirstChild("LockIndicator")
	local lockText = indicator:FindFirstChild("LockText")

	if bestTarget then
		if lockIndicator then
			lockIndicator.ImageTransparency = 0.3
		end
		if lockText then
			lockText.TextTransparency = 0
		end
	else
		if lockIndicator then
			lockIndicator.ImageTransparency = 1
		end
		if lockText then
			lockText.TextTransparency = 1
		end
	end
end

function AimIndicator.initialize()
	indicator = createIndicator()
	RunService.RenderStepped:Connect(updateAimAssist)
	return true
end

function AimIndicator.setPossession(newHasBall)
	hasBall = newHasBall
end

return AimIndicator