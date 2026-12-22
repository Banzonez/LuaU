local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local GunHandler = script.Parent.GunHandler
local AMMOS = require(ReplicatedStorage.Shared.AMMOS)
local Gun = ServerStorage.Gun -- Default weapon

-- EVENT USED TO SEND THE FIRE SIGNAL
local FireEvent = Instance.new("RemoteEvent")
FireEvent.Name = "FireEvent"
FireEvent.Parent = ReplicatedStorage

local RechargeEvent = Instance.new("RemoteEvent")
RechargeEvent.Name = "RechargeEvent"
RechargeEvent.Parent = ReplicatedStorage

local giveGunEvent = Instance.new("BindableFunction")
giveGunEvent.Name = "GiveGun"
giveGunEvent.Parent = ServerScriptService

local AMMOS_TYPES = AMMOS[1]
local DEFAULT_AMMOS = AMMOS[2]

local function resetMunition(player)
	player:SetAttribute("Reloading", false)
	player:SetAttribute("MunitionType", AMMOS_TYPES[1])
	player:SetAttribute("MaxMunition", DEFAULT_AMMOS.Gun)
	for _, munitionType in ipairs(AMMOS_TYPES) do
		player:SetAttribute("Munition" .. munitionType, nil)
	end
	player:SetAttribute("Munition" .. AMMOS_TYPES[1], DEFAULT_AMMOS.Gun)
end

-- GIVES THE PLAYER THE WEAPON AND ENABLES ITS SCRIPTS
local function giveTool(char, tool)
	if not tool or not tool:IsA("Tool") then
		return
	end

	local player = Players:GetPlayerFromCharacter(char)
	local humanoid = char:FindFirstChildWhichIsA("Humanoid")
	local backpack = player and player:FindFirstChildOfClass("Backpack")
	if not humanoid or not backpack then
		return
	end

	local newTool = tool:Clone()
	local handle = newTool:FindFirstChild("Handle")
	local munition = newTool:FindFirstChild("Munition")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	if
		not handle
		or not handle:IsA("BasePart")
		or not munition
		or not munition:IsA("Model")
		or not muzzle
		or not muzzle:IsA("Attachment")
	then
		newTool:Destroy()
		warn("Arma sem Handle, Muzzle ou Munition válidos:", tool.Name)
		return
	end

	for _, part in ipairs(newTool:GetDescendants()) do
		if not part:IsA("BasePart") then
			continue
		end

		part.CanCollide = false
		if part:IsDescendantOf(munition) then
			part.Anchored = true
			part.CanQuery = false
			part.CanTouch = false
			part.Transparency = 1
			continue
		end

		part.Anchored = false
		if part == handle then
			continue
		end

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = handle
	end

	local newScript = GunHandler:Clone()
	newScript.Parent = newTool
	newScript.Enabled = true
	newTool.Parent = backpack
	humanoid:EquipTool(newTool)
	return newTool
end

giveGunEvent.OnInvoke = giveTool

local function setupPlayer(player)
	local function setupCharacter(char)
		resetMunition(player)
		giveTool(char, Gun)
	end

	player.CharacterAdded:Connect(setupCharacter)
	if player.Character then
		setupCharacter(player.Character)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	setupPlayer(player)
end

require(script.Parent.GunService)
require(script.Parent.BlockService)