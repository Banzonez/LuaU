local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local label: (TextLabel | TextButton)? = nil
local atualCoins: number? = nil
local animationId = 0

local function updateCoins()
	local currentLabel = label
	local newCoins = player:GetAttribute("Coin")
	if not currentLabel or typeof(newCoins) ~= "number" or not math.isfinite(newCoins) then
		return
	end

	animationId += 1
	local id = animationId
	local oldCoins = atualCoins

	if oldCoins == nil then
		atualCoins = newCoins
		currentLabel.Text = tostring(newCoins) .. "$"
		return
	end

	local coins = oldCoins
	while id == animationId and coins ~= newCoins do
		local difference = newCoins - coins
		local direction = if difference > 0 then 1 else -1
		local step = if math.abs(difference) >= 100 then 100 else 1
		local nextCoins = coins + direction * step
		coins = if math.abs(difference) <= step or nextCoins == coins then newCoins else nextCoins

		atualCoins = coins
		currentLabel.Text = tostring(coins) .. "$"
		task.wait(0.05)
	end
end

local function bindCoinsGui(screenGui)
	if screenGui.Name ~= "Coins" or not screenGui:IsA("ScreenGui") then
		return
	end

	local coinsLabel = screenGui:WaitForChild("CoinsLabel", 5)

	if
		coinsLabel
		and (coinsLabel:IsA("TextLabel") or coinsLabel:IsA("TextButton"))
		and screenGui.Parent == playerGui
	then
		label = coinsLabel
		atualCoins = nil
		updateCoins()
	end
end

player:GetAttributeChangedSignal("Coin"):Connect(updateCoins)
playerGui.ChildAdded:Connect(bindCoinsGui)

local screenGui = playerGui:FindFirstChild("Coins")
if screenGui then
	bindCoinsGui(screenGui)
end
