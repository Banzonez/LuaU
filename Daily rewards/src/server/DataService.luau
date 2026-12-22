local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local coinData = DataStoreService:GetDataStore("Coin")
local rewardsData = DataStoreService:GetDataStore("Rewards")
local readOptions = Instance.new("DataStoreGetOptions")
readOptions.UseCache = false

local loadedData = {}
local loading = {}
local saving = {}
local closing = false

local function validateData(rewardData)
	assert(
		typeof(rewardData) == "table"
			and typeof(rewardData.firstEntry) == "number"
			and math.isfinite(rewardData.firstEntry)
			and typeof(rewardData.claimed) == "table",
		"Invalid reward data"
	)

	local claimedWeek = rewardData.claimedWeek
	local coins = rewardData.coins
	assert(
		claimedWeek == nil or typeof(claimedWeek) == "number" and claimedWeek >= 0 and claimedWeek % 1 == 0,
		"Invalid claimed week"
	)
	assert(coins == nil or typeof(coins) == "number" and math.isfinite(coins), "Invalid coins")

	return rewardData
end

local function initData(userId)
	local rewardData = rewardsData:GetAsync(userId, readOptions)
	if rewardData ~= nil then
		validateData(rewardData)
		if rewardData.coins ~= nil then
			return rewardData
		end
	end

	-- Only copies the old balance if the profile doesn't have one yet.
	local oldCoins = coinData:GetAsync(userId, readOptions)
	if oldCoins == nil then
		oldCoins = 0
	end
	assert(typeof(oldCoins) == "number" and math.isfinite(oldCoins), "Invalid coins")

	return rewardsData:UpdateAsync(userId, function(current)
		current = if current == nil
			then { firstEntry = DateTime.now().UnixTimestamp, claimedWeek = 0, claimed = {} }
			else validateData(current)

		if current.coins == nil then
			current.coins = oldCoins
		end

		return current
	end)
end

local function setData(player, rewardData)
	if player.Parent ~= Players then
		return nil
	end

	loadedData[player] = rewardData
	player:SetAttribute("Coin", rewardData.coins)
	return rewardData
end

local function getData(player)
	if loadedData[player] then
		return loadedData[player]
	end

	if closing or loading[player] or player.Parent ~= Players then
		return nil
	end

	loading[player] = true
	local ok, rewardData = pcall(initData, player.UserId)
	loading[player] = nil

	if not ok then
		warn("Failed to load data for: ", player.UserId, rewardData)
		return nil
	end

	return setData(player, rewardData)
end

local function updateData(player, change)
	if saving[player] or not getData(player) or closing or player.Parent ~= Players then
		return false
	end

	saving[player] = true
	local ok, rewardData = pcall(rewardsData.UpdateAsync, rewardsData, player.UserId, function(current)
		if current ~= nil then
			return change(validateData(current))
		end
		return nil
	end)
	saving[player] = nil

	if not ok then
		warn("Failed to save reward for", player.UserId, rewardData)
		rewardData = nil
	end

	if not rewardData then
		-- The next attempt reads the latest profile if the save response was lost.
		loadedData[player] = nil
		return false
	end

	setData(player, rewardData)
	return true
end

Players.PlayerAdded:Connect(getData)
Players.PlayerRemoving:Connect(function(player)
	loadedData[player] = nil
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.defer(getData, player)
end

-- Waits for saves already in progress before the server closes.
game:BindToClose(function()
	closing = true

	while next(saving) do
		task.wait()
	end
end)

return { getData = getData, updateData = updateData }
