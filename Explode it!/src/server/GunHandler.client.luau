local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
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
	[Enum.KeyCode.X] = 2,
}

local Ammos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AMMOS"))
local AMMOS_TYPES = Ammos[1]
local DEFAULT_AMMOS = Ammos[2]

local FOV_VARIATION = 1
local FOVInfo = TweenInfo.new(0.05, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, true)

-- FUNÇÃO QUE FAZ O FOV DO PLAYER PISCAR
local function FOVEffect(player: Player)
	local playerFOV = currentCamera.FieldOfView
	local FOVTween = TweenService:Create(currentCamera, FOVInfo, {
		FieldOfView = playerFOV - FOV_VARIATION,
	})

	task.spawn(function()
		FOVTween:Play()
	end)
end

-- Mostra a munição pro player
-- Funciona usando apenas o tipo para verificar pois ele é configurado toda vez no server.
local function updateAmmoLabel(attribute)
	local munitionType = gun:GetAttribute("MunitionType") or AMMOS_TYPES[1]
	local munitionName = "Munition" .. munitionType
	if attribute and attribute ~= "MunitionType" and attribute ~= munitionName then
		return
	end

	local maxMunition = DEFAULT_AMMOS[gun.Name][munitionType]
	local munition = gun:GetAttribute(munitionName) or maxMunition
	AmmoLabel.Text = string.format("%d/%d", munition, maxMunition)
	FOVEffect(player)
end

-- MOSTRA MUNIÇÃO
local isGunOnCharacter = gun.Parent == player.Character
if AmmoLabel then
	gun.AttributeChanged:Connect(updateAmmoLabel)
	gun.Unequipped:Connect(function()
		AmmoLabel.Visible = false
	end)
	gun.Equipped:Connect(function()
		AmmoLabel.Visible = true
	end)
	updateAmmoLabel()
	AmmoLabel.Visible = isGunOnCharacter
end

if isGunOnCharacter then
	RechargeEvent:FireServer()
else
	gun.Equipped:Once(function()
		RechargeEvent:FireServer()
	end)
end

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
