local GameConfig = {
	Throwing = {
		maxChargeTime = 0.8,
		baseSpeed = 200,
		minSpeed = 200,
		maxSpeed = 550,

		minChargeMultiplier = 1.0,
		maxChargeMultiplier = 1.2,

		throwingWalkSpeed = 14,
		projectileSpawnTime = 0.32,
		throwAnimationDuration = 1,
	},

	Momentum = {
		minMomentum = 0,
		maxMomentum = 100,
		successfulCatchGain = 25,
		perfectDodgeGain = 15,
		roundCarryOverTime = 5,
		minMomentumMultiplier = 1.0,
		maxMomentumMultiplier = 1.4,
	},

	Catch = {
		windowDuration = 3.4,
		radius = 2.875,
		canCatchOwnTeam = false,
		transferBallOnCatch = true,
		destroyBallOnCatch = false,
		cooldown = 0.5,
	},

	Dodge = {
		windowDuration = 5,
		iframeDuration = 5,
		cooldown = 1.0,

		leftDodgeAnimation = "rbxassetid://77180253352208",
		rightDodgeAnimation = "rbxassetid://79660255962956",

		animationFadeIn = 0.15,
		animationHold = 0.3,
		animationFadeOut = 0.25,

		canDodgeWhileCharging = true,
		catchTakesPriority = true,
	},

	Hitbox = {
		hitRadius = 2.5,
		minHitSpeed = 10,
		maxCheckDistance = 200,
		useSweptDetection = true,
		sweptRaycastSegments = 4,
	},

	Pickup = {
		radius = 2.5,
		cooldown = 0.2,
		ballIdleTime = 0.5,
		maxBallsInWorld = 3,
	},

	AimAssist = {
		enabled = true,
		range = 150,
		angle = 30,
		targetPrediction = true,
	},

	Animations = {
		charging = "rbxassetid://86471388366180",
		chargedPose = "rbxassetid://75626230118456",
		throw = "rbxassetid://74390723077615",
		catch = "rbxassetid://128105996826656",
		chargingDuration = 0.25,
	},

	Movement = {
		normalWalkSpeed = 16,
		chargingWalkSpeed = 6,
	},

	Physics = {
		gravity = Vector3.new(0, -28, 0),
		airDensity = 0.5,
		dragCoefficient = 0.3,
		dragMultiplier = 0.03,
		bounceRestitution = 1,
		overrideMass = nil,
		overrideRadius = 0.95,
	},

	VFX = {
		dashEnabled = true,
		dashFolderName = "DashVFX",
		dashEmitCount = 3,
		dashDebugMode = true,
		dashPartSize = Vector3.new(4, 5, 3),
		dashPartOffset = Vector3.new(0, 0, 0),
	},
}

return GameConfig