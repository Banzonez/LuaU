local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local GunHandler = script.Parent.GunHandler
local AMMOS = require(ReplicatedStorage.Shared.AMMOS)
local Gun = ServerStorage.Gun -- Arma padrão

-- EVENTO USADO PARA ENVIAR SINAL DE TIRO
local FireEvent = Instance.new("RemoteEvent")
FireEvent.Name = "FireEvent"
FireEvent.Parent = ReplicatedStorage

local RechargeEvent = Instance.new("RemoteEvent")
RechargeEvent.Name = "RechargeEvent"
RechargeEvent.Parent = ReplicatedStorage

local giveGunEvent = Instance.new("BindableEvent")
giveGunEvent.Name = "GiveGun"
giveGunEvent.Parent = ServerScriptService

local AMMOS_TYPES = AMMOS[1]

local attributes = {
	"MaxMunition",
	"MunitionType",
}

for i, k in ipairs(AMMOS_TYPES) do
	table.insert("Munition" .. k)
end

local function deleteOldInformations(player)
	for i, k in ipairs(attributes) do
		player:SetAttribute(k, nil)
	end
end

-- DÁ A ARMA E ATIVA SCRIPTS
local function giveTool(char, tool, script, player)
	deleteOldInformations(player)

	script = script or GunHandler

	local newTool = tool:Clone()
	local newScript = script:Clone()

	local handle = newTool.Handle
	for _, part in pairs(newTool:GetDescendants()) do
		if not part:IsA("BasePart") then
			continue
		end

		part.CanCollide = false
		if part.name == "Munition" then
			part.Anchored = true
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

	newScript.Parent = newTool
	newTool.Parent = char
	newScript.Enabled = true
end

Players.PlayerAdded:Connect(function(player: Player)
	player.CharacterAdded:Connect(function(char: Model)
		giveTool(char, Gun, GunHandler, player)
	end)
end)

giveGunEvent.Event:Connect(giveTool)

-- Habilita o sistema de tiro no jogo
require(script.Parent.GunService)
