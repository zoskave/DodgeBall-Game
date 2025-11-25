--!strict

export type RoundState = 
	"Title" 
| "Lobby" 
| "Countdown" 
| "StartAnimation" 
| "InProgress" 
| "RoundEnd" 
| "Intermission"

export type Team = "Red" | "Blue" | "None"

export type UIState = 
	"ShowTitle" 
| "ShowLobby" 
| "ShowCountdown" 
| "ShowStartAnimation" 
| "ShowGameplay" 
| "ShowResults" 
| "ShowIntermission"

export type PlayerData = {
	health: number,
	team: Team,
	isAlive: boolean,
	eliminations: number,
	isReady: boolean,
}

export type RoundResult = {
	winningTeam: Team,
	redTeamAlive: number,
	blueTeamAlive: number,
	duration: number,
}

export type UIStatePacket = {
	uiState: UIState,
	data: {
		playersReady: number?,
		playersNeeded: number?,
		countdownSeconds: number?,
		roundElapsedTime: number?,
		winningTeam: Team?,
		redAlive: number?,
		blueAlive: number?,
		intermissionSeconds: number?,
	}?,
}

export type TimerUpdatePacket = {
	countdownRemaining: number?,
	roundElapsedTime: number?,
	intermissionRemaining: number?,
}

export type TeamAssignmentPacket = {
	team: Team,
}

export type HealthUpdatePacket = {
	health: number,
	maxHealth: number,
}

export type PlayerEliminatedPacket = {
	victimName: string,
	attackerName: string?,
	remainingPlayers: number,
}

return {}