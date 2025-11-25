local ServerScriptService = game:GetService("ServerScriptService")

local RoundSystem = require(ServerScriptService.Server.RoundSystem)
local GameManager = require(ServerScriptService.Server.GameplaySystems.Managers.GameManager)
local CollisionManager = require(ServerScriptService.Server.GameplaySystems.Managers.CollisionManager)

print("[ServerMain] Initializing systems...")

CollisionManager.initialize()

local roundSystem = RoundSystem.new()
roundSystem:start()

GameManager.initialize(roundSystem)

print("[ServerMain] All systems initialized")