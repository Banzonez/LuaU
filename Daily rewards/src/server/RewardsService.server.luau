local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local dataService = require("./DataService")
local rewardValues: { number } = require(ReplicatedStorage.Shared.Rewards)

local oneDay = 24 * 60 * 60
local oneWeek = oneDay * #rewardValues
local lastRequest = {}

-- The week starts the first time the player joins; Claiming a reward does not reset the timer.
local function calculateDate(rewardData)
	local now = DateTime.now().UnixTimestamp
	local difference = math.max(0, now - rewardData.firstEntry)
	local weeks = math.floor(difference / oneWeek)
	local weekStart = rewardData.firstEntry + weeks * oneWeek

	return {
		now = now,
		weeks = weeks,
		weekStart = weekStart,
		weekEndsAt = weekStart + oneWeek,
	}
end

local function rewardReadyAt(date, index)
	return date.weekStart + (index - 1) * oneDay
end

-- Sends the client the claim status for each reward this week.
local function calculateTimeLeft(player)
	local rewardData = dataService.getData(player)

	if not rewardData then
		return false
	end

	local date = calculateDate(rewardData)
	local claimed = if (rewardData.claimedWeek or 0) == date.weeks then rewardData.claimed else {}
	local informations = {}

	for i = 1, #rewardValues do
		informations[i] = if table.find(claimed, i) then "COLLECTED" else rewardReadyAt(date, i)
	end

	return informations, date.weekEndsAt, date.now
end

local function claimReward(player, index, weekEndsAt)
	if typeof(index) ~= "number" or not rewardValues[index] then
		return false
	end

	return dataService.updateData(player, function(rewardData)
		if rewardData.coins == nil then
			return nil
		end

		local calculatedDate = calculateDate(rewardData)
		local timeToCollect = rewardReadyAt(calculatedDate, index)

		if weekEndsAt ~= calculatedDate.weekEndsAt or calculatedDate.now < timeToCollect then
			return nil
		end

		local claimedWeek = rewardData.claimedWeek or 0
		if claimedWeek > calculatedDate.weeks then
			return nil
		elseif claimedWeek < calculatedDate.weeks then
			rewardData.claimed = {}
			rewardData.claimedWeek = calculatedDate.weeks
		end

		if table.find(rewardData.claimed, index) then
			return nil
		end

		-- Saves the claim and the balance together so they can't be saved separately.
		table.insert(rewardData.claimed, index)
		rewardData.coins += rewardValues[index]

		return rewardData
	end)
end

local rewardFunction = Instance.new("RemoteFunction")
rewardFunction.Name = "RewardFunction"
rewardFunction.OnServerInvoke = function(player, message, index, weekEndsAt)
	if message ~= "TimeLeft" and message ~= "TryToClaim" then
		return false
	end

	local requests = lastRequest[player] or {}
	local now = time()

	local lastTime = requests[message]
	if lastTime and now - lastTime < 0.5 then
		return false
	end

	requests[message] = now
	lastRequest[player] = requests

	if message == "TimeLeft" then
		return calculateTimeLeft(player)
	end

	return claimReward(player, index, weekEndsAt)
end

rewardFunction.Parent = ReplicatedStorage

Players.PlayerRemoving:Connect(function(player)
	lastRequest[player] = nil
end)
