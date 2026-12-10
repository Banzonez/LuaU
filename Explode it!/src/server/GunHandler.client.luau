local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerMouse = player:GetMouse()

local currentCamera = workspace.CurrentCamera

local gun = script.Parent

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")

gun.Activated:Connect(function()
	local MouseRay = currentCamera:ScreenPointToRay(playerMouse.X, playerMouse.Y)

	FireEvent:FireServer(MouseRay)
end)
