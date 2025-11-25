--!strict

local Config = {}

Config.MinPlayers = 1
Config.MaxPlayersPerTeam = 4

Config.PlayerHealth = 1

Config.CountdownDuration = 10
Config.StartAnimationDuration = 3
Config.ResultsDisplayDuration = 5
Config.IntermissionDuration = 5

Config.TimerUpdateInterval = 1

Config.SpawnHeightOffset = 3
Config.SpawnRandomRadius = 5

Config.LobbySpawn = workspace:WaitForChild("Lobby")
Config.SpectatorSpawn = workspace:WaitForChild("Spectator")
Config.RoundSpawn = workspace:WaitForChild("Round")
Config.RedSpawn = workspace:WaitForChild("RedSpawn")
Config.BlueSpawn = workspace:WaitForChild("BlueSpawn")

return Config