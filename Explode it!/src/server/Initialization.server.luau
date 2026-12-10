local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GunModule = script.Parent.GunService
local GunHandler = script.Parent.GunHandler
local Gun = ServerStorage.Gun

-- EVENTO USADO PARA ENVIAR SINAL DE TIRO
local FireEvent = Instance.new("RemoteEvent")
FireEvent.Name = "FireEvent"
FireEvent.Parent = ReplicatedStorage

local RechargeEvent = Instance.new("RemoteEvent")
RechargeEvent.Name = "RechargeEvent"
RechargeEvent.Parent = ReplicatedStorage

-- DÁ A ARMA E ATIVA SCRIPTS
local function giveTool(char, tool, script)
	local newTool = tool:Clone()
	local newScript = script:Clone()

	newScript.Parent = newTool
	newTool.Parent = char
	newScript.Enabled = true
end

Players.PlayerAdded:Connect(function(player: Player)
	player.CharacterAdded:Connect(function(char: Model)
		giveTool(char, Gun, GunHandler)
	end)
end)

require(GunModule)
