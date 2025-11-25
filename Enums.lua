--!strict

local Enums = {}

Enums.RoundState = {
	Title = "Title",
	Lobby = "Lobby",
	Countdown = "Countdown",
	StartAnimation = "StartAnimation",
	InProgress = "InProgress",
	RoundEnd = "RoundEnd",
	Intermission = "Intermission",
}

Enums.Team = {
	Red = "Red",
	Blue = "Blue",
	None = "None",
}

Enums.UIState = {
	ShowTitle = "ShowTitle",
	ShowLobby = "ShowLobby",
	ShowCountdown = "ShowCountdown",
	ShowStartAnimation = "ShowStartAnimation",
	ShowGameplay = "ShowGameplay",
	ShowResults = "ShowResults",
	ShowIntermission = "ShowIntermission",
}

return Enums