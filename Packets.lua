local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ByteNet = require(ReplicatedStorage.Modules.ByteNet)

return ByteNet.defineNamespace("Game", function()
	return {
		uiStateChanged = ByteNet.definePacket({
			value = ByteNet.struct({
				uiState = ByteNet.string,
				playersReady = ByteNet.uint8,
				playersNeeded = ByteNet.uint8,
				countdownSeconds = ByteNet.uint8,
				roundElapsedTime = ByteNet.uint16,
				winningTeam = ByteNet.string,
				redAlive = ByteNet.uint8,
				blueAlive = ByteNet.uint8,
				intermissionSeconds = ByteNet.uint8,
			}),
		}),

		timerUpdate = ByteNet.definePacket({
			value = ByteNet.struct({
				countdownRemaining = ByteNet.uint8,
				roundElapsedTime = ByteNet.uint16,
				intermissionRemaining = ByteNet.uint8,
			}),
		}),

		playerReady = ByteNet.definePacket({
			value = ByteNet.struct({}),
			reliabilityType = "reliable",
		}),

		teamAssigned = ByteNet.definePacket({
			value = ByteNet.struct({
				team = ByteNet.string,
			}),
		}),

		healthUpdated = ByteNet.definePacket({
			value = ByteNet.struct({
				health = ByteNet.uint8,
				maxHealth = ByteNet.uint8,
			}),
		}),

		playerEliminated = ByteNet.definePacket({
			value = ByteNet.struct({
				victimName = ByteNet.string,
				attackerName = ByteNet.string,
				remainingPlayers = ByteNet.uint8,
			}),
		}),

		throw = ByteNet.definePacket({
			value = ByteNet.struct({
				chargePercent = ByteNet.float64,
				mouseTargetX = ByteNet.float64,
				mouseTargetY = ByteNet.float64,
				mouseTargetZ = ByteNet.float64,
				directionX = ByteNet.float64,
				directionY = ByteNet.float64,
				directionZ = ByteNet.float64,
				walkSpeed = ByteNet.float64,
			}),
		}),

		catch = ByteNet.definePacket({
			value = ByteNet.struct({
				timestamp = ByteNet.float64,
			}),
		}),

		dash = ByteNet.definePacket({
			value = ByteNet.struct({
				timestamp = ByteNet.float64,
			}),
		}),

		possessionChanged = ByteNet.definePacket({
			value = ByteNet.struct({
				hasBall = ByteNet.bool,
			}),
		}),

		playerHit = ByteNet.definePacket({
			value = ByteNet.struct({}),
		}),
	}
end)