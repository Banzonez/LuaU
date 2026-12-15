local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerMouse = player:GetMouse()
local playerGui = player:WaitForChild("PlayerGui")

local currentCamera = workspace.CurrentCamera

local gun: Tool = script.Parent
local munition = gun:WaitForChild("Munition")

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")
local RechargeEvent = ReplicatedStorage:WaitForChild("RechargeEvent")
local ExplosionVFX = ReplicatedStorage:WaitForChild("ExplosionVFX")

local ScreenGui = playerGui:WaitForChild("ScreenGui")
local AmmoLabel = ScreenGui:WaitForChild("AmmoLabel")

local Ammos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AMMOS"))
local AMMOS_TYPES = Ammos[1]
local DEFAULT_AMMOS = Ammos[2]

local FOV_VARIATION = 1
local FOVInfo = TweenInfo.new(0.05, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, true)

local inputs = {
	[Enum.KeyCode.Z] = 1,
	[Enum.KeyCode.X] = 2,
}

local munitions = {}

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

local function shotEffect(origin, finalPoint)
	-- Explosão na ponta da arma
	local newVFX: Model = gun:FindFirstChild(ExplosionVFX.Name) or ExplosionVFX:Clone()
	local muzzle = gun:FindFirstChild("Muzzle")
	if not muzzle then
		newVFX:Destroy()
		return
	end

	newVFX:PivotTo(muzzle:GetPivot())
	newVFX.Parent = gun

	local primaryPart = newVFX.PrimaryPart
	if primaryPart then
		primaryPart.Position = origin
	end

	local emmiter = newVFX:FindFirstDescendant("ParticleEmitter")
	if emmiter then
		emmiter:Emit()
	end

	-- Tiro
	local newMunition: Model = munition:Clone()
	newMunition.Parent = workspace
	newMunition:PivotTo(CFrame.new(origin))
	munitions[newMunition] = finalPoint
end

-- Mostra a munição pro player
-- Funciona usando apenas o tipo para verificar pois ele é configurado toda vez no server.
local isReloading = false
local function attributeChanged(attribute)
	if attribute == "Reloading" and player:GetAttribute(attribute) then
		isReloading = true

		local oldText = AmmoLabel.Text
		AmmoLabel.Text = "..."

		while player:GetAttribute(attribute) do
			task.wait()
		end

		AmmoLabel.Text = oldText
		isReloading = false
		return
	end

	local munitionType = player:GetAttribute("MunitionType") or AMMOS_TYPES[1]
	local munitionName = "Munition" .. munitionType

	-- Tem que ser munição normal ou tipo da munição para prosseguir.
	if (attribute and attribute ~= "MunitionType" and attribute ~= munitionName) or isReloading then
		return
	end

	local maxMunition = DEFAULT_AMMOS[gun.Name]
	local munition = player:GetAttribute(munitionName) or maxMunition
	AmmoLabel.Text = string.format("%d/%d", munition, maxMunition)

	-- Só aplica efeito de FOV se realmente atirou
	if attribute ~= "MunitionType" then
		FOVEffect(player)
	end
end

-- MOSTRA MUNIÇÃO
local isEquipped = gun.Parent == player.Character
if AmmoLabel then
	player.AttributeChanged:Connect(attributeChanged)
	gun.Unequipped:Connect(function()
		AmmoLabel.Visible = false
	end)
	gun.Equipped:Connect(function()
		AmmoLabel.Visible = true
	end)
	gun.Destroying:Once(function()
		AmmoLabel.Visible = false
	end)
	attributeChanged()
	AmmoLabel.Visible = isEquipped
end

if isEquipped then
	RechargeEvent:FireServer()
else
	gun.Equipped:Once(function()
		RechargeEvent:FireServer()
	end)
end

-- RECARREGA A ARMA, OU TROCA DE MUNIÇÃO(Trocando de arma também)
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

-- Atualiza posição das munições
RunService.Heartbeat:Connect(function(delta: number)
	for munition, finalPoint in pairs(munitions) do
		munition:PivotTo(CFrame.lookAt(munition:GetPivot().Position + 0.1 + delta, finalPoint))
	end
end)

-- Efeito ao atirar
FireEvent.OnClientEvent:Connect(shotEffect)
