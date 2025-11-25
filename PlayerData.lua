local PlayerDataUtil = {}

local playerDataStores = {}

function PlayerDataUtil.createStore(storeName, defaultData)
	if playerDataStores[storeName] then
		warn(string.format("[PlayerData] Store '%s' already exists", storeName))
		return playerDataStores[storeName]
	end

	local store = {
		data = {},
		defaultData = defaultData,
	}

	function store:get(player)
		if not player or not player.UserId then
			warn("[PlayerData] Invalid player provided")
			return nil
		end

		local userId = player.UserId
		if not self.data[userId] then
			self.data[userId] = {}
			for key, value in pairs(self.defaultData) do
				self.data[userId][key] = value
			end
		end

		return self.data[userId]
	end

	function store:set(player, key, value)
		local data = self:get(player)
		if data then
			data[key] = value
		end
	end

	function store:clear(player)
		if not player or not player.UserId then
			return
		end
		self.data[player.UserId] = nil
	end

	function store:getAll()
		local copy = {}
		for userId, data in pairs(self.data) do
			copy[userId] = {}
			for key, value in pairs(data) do
				copy[userId][key] = value
			end
		end
		return copy
	end

	playerDataStores[storeName] = store
	return store
end

function PlayerDataUtil.getStore(storeName)
	return playerDataStores[storeName]
end

return PlayerDataUtil