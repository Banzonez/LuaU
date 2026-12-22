local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local rewardFunction = Instance.new("RemoteFunction")
rewardFunction.Name = "RewardFunction"
rewardFunction.Parent = ReplicatedStorage

local dataService = require("./DataService")
local rewardValues: { number: number } = require(ReplicatedStorage.Shared.Rewards)

local oneDay = 24 * 60 * 60
local oneWeek = oneDay * 7

-- Calcula tudo que é preciso para realizar verificações e entregar as recompensas, além dos avisos visuais.
local function calculateDate(player, rewardData)
	local firstEntry = rewardData.firstEntry
	local difference = DateTime.now().UnixTimestamp - firstEntry
	local weeks = math.floor(difference / oneWeek)
	local timeInThisWeek = difference - weeks * oneWeek
	local daysPassed = math.floor(timeInThisWeek / oneDay)
	local lastDayTime = timeInThisWeek - daysPassed * oneDay

	return {
		firstEntry = firstEntry,
		difference = difference,
		weeks = weeks,
		timeInThisWeek = timeInThisWeek,
		daysPassed = daysPassed,
		lastDayTime = lastDayTime,
	}
end

-- Retorna ao client a situação de coleta para cada recompensa na semana.
local function calculateTimeLeft(player)
	local rewardData = dataService.getData(player, "Rewards")
	local calculatedDate = calculateDate(player, rewardData)
	local weeks = calculatedDate.weeks
	local daysPassed = calculatedDate.daysPassed
	local lastDayTime = calculatedDate.lastDayTime

	local claimed = rewardData.claimed
	if #claimed > 0 and weeks > 0 then
		rewardData.claimed = {}
		dataService.updateData(player, "Rewards", rewardData)
	end

	local informations = {}

	for i = 1, #rewardData.claimed do
		local whichClaimed = rewardData.claimed[i]
		informations[whichClaimed] = "COLLECTED"
	end

	for i = 1, #rewardValues do
		if informations[i] then
			continue
		end

		local daysAhead = i - daysPassed
		local readyToCollect = (daysAhead < 0 and "READY TO CLAIM") or nil
		local timeLeft = lastDayTime + daysAhead * oneDay
		informations[i] = readyToCollect or timeLeft
	end

	return informations
end

local function claimReward(player, index)
	local rewardData = dataService.getData(player, "Rewards")
	local calculatedDate = calculateDate(player, rewardData)
	local timeInThisWeek = calculatedDate.timeInThisWeek
	local timeToCollect = index * oneDay

	local canCollect = timeInThisWeek >= timeToCollect

	-- Player pode coletar.
	if canCollect and not rewardData.claimed[index] then
		local reward = rewardValues[index] or 0
		local atualCoins = dataService.getData(player, "Coin") or 0
		table.insert(rewardData.claimed, index)

		dataService.updateData(player, "Rewards", rewardData)
		dataService.updateData(player, "Coin", atualCoins + reward)
	end

	return canCollect
end

-- Retorna valores ao client e realiza ações baseado no que ele precisa, decidido pelo parâmetro message.
rewardFunction.OnServerInvoke = function(player, message, index)
	if message == "TimeLeft" then
		local informations = calculateTimeLeft(player)
		return informations
	elseif message == "TryToClaim" then
		local collected = claimReward(player, index)
		return collected
	end

	return false
end
