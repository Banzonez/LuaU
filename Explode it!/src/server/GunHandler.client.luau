local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerMouse = player:GetMouse()
local playerGui = player:WaitForChild("PlayerGui")

local gun: Tool = script.Parent

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")
local RechargeEvent = ReplicatedStorage:WaitForChild("RechargeEvent")
local ExplosionVFX = ReplicatedStorage:FindFirstChild("ExplosionVFX")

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

-- MAKES THE PLAYER'S FOV BRIEFLY CHANGE
local function FOVEffect()
	local currentCamera = workspace.CurrentCamera
	if not currentCamera then
		return
	end

	local playerFOV = currentCamera.FieldOfView
	local FOVTween = TweenService:Create(currentCamera, FOVInfo, {
		FieldOfView = playerFOV - FOV_VARIATION,
	})

	FOVTween:Play()
end

local function shotEffect()
	FOVEffect()

	local handle = gun:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	if muzzle and muzzle:IsA("Attachment") and ExplosionVFX and ExplosionVFX:IsA("Model") then
		local newVFX = gun:FindFirstChild(ExplosionVFX.Name) or ExplosionVFX:Clone()
		for _, part in ipairs(newVFX:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Transparency = 1
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.AudioCanCollide = false
			end
		end

		newVFX:PivotTo(muzzle.WorldCFrame)
		newVFX.Parent = gun
		local emitter = newVFX:FindFirstChildWhichIsA("ParticleEmitter", true)
		if emitter then
			emitter:Emit()
		end
	end
end

---- Shows the player their ammo
local munitionType = if gun.Name == "RocketLauncher" then AMMOS_TYPES[2] else AMMOS_TYPES[1]
local munitionName = "Munition" .. munitionType
local maxMunition = DEFAULT_AMMOS[gun.Name]

local function updateAmmoLabel()
	if gun.Parent ~= player.Character then
		return
	end

	if player:GetAttribute("Reloading") then
		AmmoLabel.Text = "..."
	else
		local ammo = player:GetAttribute(munitionName) or maxMunition
		AmmoLabel.Text = string.format("%d/%d", ammo, maxMunition)
	end
end

local ammoChanged = player:GetAttributeChangedSignal(munitionName):Connect(updateAmmoLabel)
local reloadingChanged = player:GetAttributeChangedSignal("Reloading"):Connect(updateAmmoLabel)

gun.Unequipped:Connect(function()
	AmmoLabel.Visible = false
end)
gun.Equipped:Connect(function()
	AmmoLabel.Visible = true
	updateAmmoLabel()
end)

AmmoLabel.Visible = gun.Parent == player.Character
updateAmmoLabel()
----

-- RELOADS THE WEAPON OR SWITCHES AMMO (AND THE WEAPON ALONG WITH IT)
UserInputService.InputBegan:Connect(function(InputObject: InputObject, gameProcessed: boolean)
	if gameProcessed or gun.Parent ~= player.Character then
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

-- GETS THE SCREEN POSITION AND SENDS THE AIM RAY TO THE SERVER WHEN THE PLAYER TRIES TO FIRE
gun.Activated:Connect(function()
	local currentCamera = workspace.CurrentCamera
	if not currentCamera then
		return
	end

	local MouseRay = currentCamera:ScreenPointToRay(playerMouse.X, playerMouse.Y)

	FireEvent:FireServer(MouseRay)
end)

-- Firing effect
local shotConnection = FireEvent.OnClientEvent:Connect(function(firedGun)
	if firedGun == gun and gun.Parent == player.Character then
		shotEffect()
	end
end)

gun.Destroying:Once(function()
	ammoChanged:Disconnect()
	reloadingChanged:Disconnect()
	shotConnection:Disconnect()
end)
