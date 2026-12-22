local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local coinData = DataStoreService:GetDataStore("Coin")
local rewardsData = DataStoreService:GetDataStore("Rewards")

local rewardFunction: RemoteFunction = ReplicatedStorage.RewardFunction

type rewardData = {
	firstEntry: DateTime,
	claimed: {},
}

local datas = {
	["Coin"] = coinData,
	["Rewards"] = rewardsData,
}

-- Precisa ser em função para ter novos dados para todos.
local function initialRewardData(): rewardData
	return {
		firstEntry = DateTime.now().UnixTimestamp,
		claimed = {},
	}
end

local function initData(userId)
	coinData:SetAsync(userId, 0)
	rewardsData:SetAsync(userId, initialRewardData())
end

local function getData(player, dataName)
	return datas[dataName]:GetAsync(player.UserId)
end

local function updateData(player, dataName, value)
	local data: DataStore = datas[dataName]
	data:SetAsync(player.UserId, value)

	-- Mostra ao player seu dinheiro
	if dataName == "Coin" then
		rewardFunction:InvokeClient(player, value)
	end
end

local function onPlayerAdded(Player: Player)
	local userId = Player.UserId
	local playerCoins = coinData:GetAsync(userId)
	-- Inicializa a data para jogadores novos.
	if not playerCoins then
		initData(userId)
		return
	end

	rewardFunction:InvokeClient(Player, playerCoins)
end

-- Configura novos e existentes players
Players.PlayerAdded:Connect(onPlayerAdded)
for _, Player in pairs(Players:GetPlayers()) do
	onPlayerAdded(Player)
end

return { getData = getData, updateData = updateData }
