local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = playerGui:WaitForChild("Coins")
local label = screenGui:WaitForChild("CoinsLabel")

local rewardFunction: RemoteFunction = ReplicatedStorage:WaitForChild("RewardFunction")

local atualCoins = 0

rewardFunction.OnClientInvoke = function(newCoins)
	local oldCoins = atualCoins
	local direction = if newCoins >= oldCoins then 1 else -1
	local jumps = math.floor(math.abs(newCoins - oldCoins) / 100)
	local lastHundred = oldCoins + jumps * 100 * direction

	label.Text = tostring(oldCoins) .. "$"

	for coins = oldCoins + 100 * direction, lastHundred, 100 * direction do
		label.Text = tostring(coins) .. "$"
		task.wait(0.05)
	end

	for coins = lastHundred + direction, newCoins, direction do
		label.Text = tostring(coins) .. "$"
		task.wait(0.05)
	end

	atualCoins = newCoins
end