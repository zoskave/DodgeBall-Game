local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Packets = require(ReplicatedStorage.Shared.Network.Packets)
local Enums = require(ReplicatedStorage.Shared.Enums)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = playerGui:WaitForChild("SweaterComm")

local countdownLabel = screenGui:WaitForChild("countdown")
local leftSideButton = screenGui:WaitForChild("LeftSideButton")
local playButton = leftSideButton:WaitForChild("Play")

local frame = screenGui:WaitForChild("Frame")
local topBar = frame:WaitForChild("TopBar")
local teamLabel = topBar:FindFirstChild("TeamLabel")
local healthDisplay = topBar:FindFirstChild("HealthDisplay")
local timerLabel = topBar:FindFirstChild("TimerLabel")
local killFeedFrame = frame:FindFirstChild("KillFeed")

local testDamageButton = frame:FindFirstChild("TestDamageButton")

local resultsFrame = frame:FindFirstChild("ResultsFrame")
local resultsWinner = resultsFrame and resultsFrame:FindFirstChild("WinnerLabel")
local resultsStats = resultsFrame and resultsFrame:FindFirstChild("StatsLabel")
local intermissionLabel = frame:FindFirstChild("IntermissionLabel")

countdownLabel.Visible = false

if resultsFrame then
	resultsFrame.Visible = false
end

local COUNTDOWN_COLORS = {
	Three = Color3.fromRGB(255, 255, 255),
	Two = Color3.fromRGB(255, 200, 0),
	One = Color3.fromRGB(255, 150, 0),
	Go = Color3.fromRGB(0, 255, 0),
}

local TWEEN_DURATIONS = {
	ScaleUp = 0.15,
	Hold = 0.7,
	FadeDown = 0.2,
	GoHold = 1,
	GoFade = 0.3,
}

local function createScaleUpTween(label, targetSize, targetTransparency)
	return TweenService:Create(
		label,
		TweenInfo.new(
			TWEEN_DURATIONS.ScaleUp, 
			Enum.EasingStyle.Back, 
			Enum.EasingDirection.Out
		),
		{
			TextSize = targetSize,
			TextTransparency = targetTransparency,
		}
	)
end

local function createFadeDownTween(label, duration)
	return TweenService:Create(
		label,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1 }
	)
end

local function playCountdownNumber(number: string, color: Color3)
	countdownLabel.Text = number
	countdownLabel.TextColor3 = color
	countdownLabel.TextSize = 50
	countdownLabel.TextTransparency = 1
	countdownLabel.Visible = true

	local scaleUpTween = createScaleUpTween(countdownLabel, 150, 0)
	scaleUpTween:Play()
	scaleUpTween.Completed:Wait()

	task.wait(TWEEN_DURATIONS.Hold)

	local fadeDownTween = createFadeDownTween(countdownLabel, TWEEN_DURATIONS.FadeDown)
	fadeDownTween:Play()
	fadeDownTween.Completed:Wait()
end

local function playGoAnimation()
	countdownLabel.Text = "GO!"
	countdownLabel.TextColor3 = COUNTDOWN_COLORS.Go
	countdownLabel.TextSize = 50
	countdownLabel.TextTransparency = 1
	countdownLabel.Visible = true

	local scaleUpTween = createScaleUpTween(countdownLabel, 150, 0)
	scaleUpTween:Play()
	scaleUpTween.Completed:Wait()

	task.wait(TWEEN_DURATIONS.GoHold)

	local fadeDownTween = createFadeDownTween(countdownLabel, TWEEN_DURATIONS.GoFade)
	fadeDownTween:Play()
	fadeDownTween.Completed:Wait()

	countdownLabel.Visible = false
end

local function playStartAnimation()
	task.spawn(function()
		playCountdownNumber("3", COUNTDOWN_COLORS.Three)
		playCountdownNumber("2", COUNTDOWN_COLORS.Two)
		playCountdownNumber("1", COUNTDOWN_COLORS.One)
		playGoAnimation()
	end)
end

local function updateTeam(team: string)
	if not teamLabel then
		return
	end

	teamLabel.Text = string.format("Team: %s", team)

	if team == "Red" then
		teamLabel.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
		teamLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	elseif team == "Blue" then
		teamLabel.BackgroundColor3 = Color3.fromRGB(50, 100, 200)
		teamLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	end

	teamLabel.Visible = true
end

local function updateHealth(health: number, maxHealth: number)
	if not healthDisplay then
		return
	end

	healthDisplay.Text = string.format("%d/%d", health, maxHealth)

	if health == maxHealth then
		healthDisplay.TextColor3 = Color3.fromRGB(0, 255, 0)
	elseif health > maxHealth / 2 then
		healthDisplay.TextColor3 = Color3.fromRGB(255, 255, 0)
	else
		healthDisplay.TextColor3 = Color3.fromRGB(255, 50, 50)
	end

	healthDisplay.Visible = true
end

local function updateTimer(elapsed: number)
	if not timerLabel then
		return
	end

	local minutes = math.floor(elapsed / 60)
	local seconds = elapsed % 60
	timerLabel.Text = string.format("%d:%02d", minutes, seconds)
	timerLabel.Visible = true
end

local function createKillFeedEntry(victimName: string, attackerName: string)
	local entry = Instance.new("TextLabel")
	entry.Size = UDim2.new(1, 0, 0, 35)
	entry.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	entry.BackgroundTransparency = 0.2
	entry.Text = string.format("%s eliminated %s", attackerName, victimName)
	entry.TextColor3 = Color3.new(1, 1, 1)
	entry.TextSize = 16
	entry.Font = Enum.Font.Gotham
	entry.TextStrokeTransparency = 0.5
	entry.BorderSizePixel = 0

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = entry

	return entry
end

local function addKillFeedEntry(victimName: string, attackerName: string)
	if not killFeedFrame then
		return
	end

	local entry = createKillFeedEntry(victimName, attackerName)
	entry.Parent = killFeedFrame

	entry.BackgroundTransparency = 1
	TweenService:Create(entry, TweenInfo.new(0.3), {
		BackgroundTransparency = 0.2
	}):Play()

	task.delay(5, function()
		TweenService:Create(entry, TweenInfo.new(0.3), {
			BackgroundTransparency = 1
		}):Play()
		task.wait(0.3)
		entry:Destroy()
	end)
end

local function showResultsInCountdown(winningTeam: string)
	countdownLabel.Visible = true
	countdownLabel.Text = string.format("%s TEAM WINS!", winningTeam:upper())
	countdownLabel.TextSize = 80
	countdownLabel.TextTransparency = 0

	if winningTeam == "Red" then
		countdownLabel.TextColor3 = Color3.fromRGB(200, 50, 50)
	elseif winningTeam == "Blue" then
		countdownLabel.TextColor3 = Color3.fromRGB(50, 100, 200)
	else
		countdownLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
	end
end

local function setResultsFrameColor(winningTeam: string, frame)
	if winningTeam == "Red" then
		frame.BackgroundColor3 = Color3.fromRGB(150, 30, 30)
	elseif winningTeam == "Blue" then
		frame.BackgroundColor3 = Color3.fromRGB(30, 80, 150)
	else
		frame.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	end
end

local function showResults(winningTeam: string, redAlive: number, blueAlive: number)
	if not resultsFrame or not resultsWinner or not resultsStats then
		showResultsInCountdown(winningTeam)
		return
	end

	resultsFrame.Visible = true

	setResultsFrameColor(winningTeam, resultsFrame)

	resultsWinner.Text = string.format("%s TEAM WINS!", winningTeam:upper())
	resultsStats.Text = string.format(
		"Red Team: %d alive  |  Blue Team: %d alive",
		redAlive,
		blueAlive
	)
end

local function hideResults()
	if resultsFrame then
		resultsFrame.Visible = false
	end
	countdownLabel.Visible = false
end

local function updateIntermission(seconds: number)
	local text = string.format("Next round in: %ds", seconds)

	if intermissionLabel then
		intermissionLabel.Text = text
		intermissionLabel.Visible = true
	else
		countdownLabel.Visible = true
		countdownLabel.Text = text
		countdownLabel.TextSize = 50
		countdownLabel.TextTransparency = 0
		countdownLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
end

local function hideHUD()
	if teamLabel then teamLabel.Visible = false end
	if healthDisplay then healthDisplay.Visible = false end
	if timerLabel then timerLabel.Visible = false end
	if killFeedFrame then killFeedFrame.Visible = false end
end

local function showHUD()
	if teamLabel then teamLabel.Visible = true end
	if healthDisplay then healthDisplay.Visible = true end
	if timerLabel then timerLabel.Visible = true end
	if killFeedFrame then killFeedFrame.Visible = true end
end

playButton.MouseButton1Click:Connect(function()
	Packets.playerReady.send({})
end)

local PLAY_BUTTON_COLORS = {
	Normal = Color3.fromRGB(50, 200, 50),
	Hover = Color3.fromRGB(60, 220, 60),
}

playButton.MouseEnter:Connect(function()
	TweenService:Create(playButton, TweenInfo.new(0.2), {
		BackgroundColor3 = PLAY_BUTTON_COLORS.Hover
	}):Play()
end)

playButton.MouseLeave:Connect(function()
	TweenService:Create(playButton, TweenInfo.new(0.2), {
		BackgroundColor3 = PLAY_BUTTON_COLORS.Normal
	}):Play()
end)

if testDamageButton then
	testDamageButton.MouseButton1Click:Connect(function()
		local testDamageEvent = ReplicatedStorage:FindFirstChild("TestDamage")
		if not testDamageEvent then
			return
		end

		testDamageEvent:FireServer()
	end)
end

Packets.uiStateChanged.listen(function(data)
	if data.uiState == Enums.UIState.ShowTitle then
		hideHUD()
		hideResults()
		countdownLabel.Visible = false

	elseif data.uiState == Enums.UIState.ShowLobby then
		hideHUD()
		hideResults()
		countdownLabel.Visible = false

	elseif data.uiState == Enums.UIState.ShowCountdown then
		hideHUD()
		hideResults()
		countdownLabel.Visible = false

	elseif data.uiState == Enums.UIState.ShowStartAnimation then
		hideHUD()
		hideResults()
		playStartAnimation()

	elseif data.uiState == Enums.UIState.ShowGameplay then
		showHUD()
		hideResults()
		countdownLabel.Visible = false

	elseif data.uiState == Enums.UIState.ShowResults then
		hideHUD()
		showResults(data.winningTeam, data.redAlive, data.blueAlive)

	elseif data.uiState == Enums.UIState.ShowIntermission then
		hideHUD()
		hideResults()
		updateIntermission(data.intermissionSeconds)
	end
end)

Packets.timerUpdate.listen(function(data)
	if data.roundElapsedTime and data.roundElapsedTime > 0 then
		updateTimer(data.roundElapsedTime)
	end

	if data.intermissionRemaining and data.intermissionRemaining > 0 then
		updateIntermission(data.intermissionRemaining)
	end
end)

Packets.teamAssigned.listen(function(data)
	updateTeam(data.team)
end)

Packets.healthUpdated.listen(function(data)
	updateHealth(data.health, data.maxHealth)
end)

-- Death VFX is now handled server-side in PlayerManager.lua
-- The server will clone DeathHighlight and DeathVFX when players are hit
-- Packets.playerHit.listen(function(data)
-- 	local character = player.Character
-- 	if not character then
-- 		return
-- 	end
-- 
-- 	local existingHighlight = character:FindFirstChild("HitHighlight")
-- 	if existingHighlight then
-- 		existingHighlight:Destroy()
-- 	end
-- 
-- 	local highlight = Instance.new("Highlight")
-- 	highlight.Name = "HitHighlight"
-- 	highlight.FillColor = Color3.fromRGB(255, 0, 0)
-- 	highlight.OutlineColor = Color3.fromRGB(255, 0, 0)
-- 	highlight.FillTransparency = 0.5
-- 	highlight.OutlineTransparency = 0
-- 	highlight.Parent = character
-- 
-- 	task.delay(0.5, function()
-- 		if highlight and highlight.Parent then
-- 			highlight:Destroy()
-- 		end
-- 	end)
-- end)

Packets.playerEliminated.listen(function(data)
	addKillFeedEntry(data.victimName, data.attackerName)
end)