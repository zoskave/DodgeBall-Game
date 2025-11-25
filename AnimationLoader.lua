local ContentProvider = game:GetService("ContentProvider")

local AnimationLoader = {}
local loadedAnimations = {}

function AnimationLoader.preload(animationIds)
	local instances = {}

	for _, id in ipairs(animationIds) do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		table.insert(instances, animation)
	end

	local success, err = pcall(function()
		ContentProvider:PreloadAsync(instances)
	end)

	if not success then
		warn("[AnimationLoader] Preload failed: " .. tostring(err))
	end

	for _, instance in ipairs(instances) do
		instance:Destroy()
	end

	return success
end

function AnimationLoader.load(character, animationId, priority, looped)
	if not character then
		warn("[AnimationLoader] No character provided")
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		warn("[AnimationLoader] No Humanoid found")
		return nil
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local animation = Instance.new("Animation")
	animation.AnimationId = animationId

	local track = animator:LoadAnimation(animation)
	track.Priority = priority or Enum.AnimationPriority.Action
	track.Looped = looped or false

	animation:Destroy()

	return track
end

function AnimationLoader.playWithCleanup(character, animationId, priority, looped, fadeTime)
	local track = AnimationLoader.load(character, animationId, priority, looped)
	if not track then
		return nil
	end

	fadeTime = fadeTime or 0.1
	track:Play(fadeTime, 1, 1)

	local connection
	connection = track.Stopped:Connect(function()
		if connection then
			connection:Disconnect()
		end
	end)

	return track, connection
end

return AnimationLoader