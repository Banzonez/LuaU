local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local createBlockEvent = ReplicatedStorage:WaitForChild("CreateBlock")

local function connectScreenGui(screenGui)
	if screenGui.Name ~= "ScreenGui" or not screenGui:IsA("ScreenGui") then
		return
	end

	local textBox = screenGui:WaitForChild("TextBox", 5)
	if not textBox or not textBox:IsA("TextBox") then
		return
	end

     textBox.Visible = true

	textBox.FocusLost:Connect(function(enterPressed)
		if not enterPressed then
			return
		end

          -- Prepares the text for splitting and validates it.
		local sizes = string.split(string.lower(textBox.Text), "x")
		if #sizes ~= 3 then
			return
		end

		local x = tonumber(sizes[1])
		local y = tonumber(sizes[2])
		local z = tonumber(sizes[3])
		if x and y and z then
			createBlockEvent:FireServer(Vector3.new(x, y, z))
		end
	end)
end

local screenGui = playerGui:WaitForChild("ScreenGui", 10)
if screenGui then
	connectScreenGui(screenGui)
end
