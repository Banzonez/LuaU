local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerMouse = player:GetMouse()
local playerGui = player:WaitForChild("PlayerGui")

local currentCamera = workspace.CurrentCamera

local gun: Tool = script.Parent

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")
local RechargeEvent = ReplicatedStorage:WaitForChild("RechargeEvent")

local ScreenGui = playerGui:WaitForChild("ScreenGui")
local AmmoLabel = ScreenGui:WaitForChild("AmmoLabel")

local inputs = {
	[Enum.KeyCode.Z] = 1,
	[Enum.KeyCode.X] = 2
}

-- MOSTRA MUNIÇÃO
if AmmoLabel then
	gun:GetAttributeChangedSignal("Munition"):Connect(function()
		local munition = gun:GetAttribute("Munition")
		local maxMunition = gun:GetAttribute("MaxMunition")
		AmmoLabel.Text = string.format("%d/%d", munition, maxMunition)
	end)
	gun.Unequipped:Connect(function()
		AmmoLabel.Visible = false
	end)
	gun.Equipped:Connect(function()
		AmmoLabel.Visible = true
	end)
end

-- CONFIGURA A ARMA E SUAS MUNIÇÕES
gun.Equipped:Once(function()
	RechargeEvent:FireServer(gun)
end)

-- RECARREGA A ARMA, OU TROCA DE MUNIÇÃO
UserInputService.InputBegan:Connect(function(InputObject: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	local input = InputObject.KeyCode
	local ammoNumber = inputs[input]
	if input == Enum.KeyCode.R then
		RechargeEvent:FireServer()
	elseif ammoNumber then
		RechargeEvent:FireServer(ammoNumber)
	end
end)

-- PEGA PONTO NA TELA E ENVIA PRO SERVIDOR AO TENTAR ATIRAR
gun.Activated:Connect(function()
	local MouseRay = currentCamera:ScreenPointToRay(playerMouse.X, playerMouse.Y)

	FireEvent:FireServer(MouseRay)
end)
