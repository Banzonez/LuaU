local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screenGui = playerGui:WaitForChild("DailyRewards")
local frame = screenGui:WaitForChild("MainFrame")
local button = screenGui:WaitForChild("OpenFrame")

local template = frame:WaitForChild("Template")

local buttonClosed = button.BackgroundColor3 == button:GetAttribute("ClosedColor")

local UIScale = frame:WaitForChild("UIScale")
local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
local closeTween = TweenService:Create(UIScale, tweenInfo, { Scale = 0 })
local openTween = TweenService:Create(UIScale, tweenInfo, { Scale = 1 })

local rewardFunction: RemoteFunction = ReplicatedStorage:WaitForChild("RewardFunction")
local rewards = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rewards"))

-- Formata o número (tempo restante) em 0:00:00:00 ou 00:00:00
local function formatText(seconds: number): string
	local totalSeconds = math.max(0, math.ceil(seconds))
	local days = math.floor(totalSeconds / 86400)
	local hours = math.floor(totalSeconds / 3600) % 24
	local minutes = math.floor(totalSeconds / 60) % 60
	local remainingSeconds = totalSeconds % 60

	local timeText = string.format("%02d:%02d:%02d", hours, minutes, remainingSeconds)
	if days > 0 then
		return string.format("%d:%s", days, timeText)
	end

	return tostring(timeText)
end

-- Cria o template e configura ele
local function createButton(template, text, timeLeft, index)
	local newTemplate = template:Clone()
	local newButton = newTemplate.TextButton
	local time = tonumber(timeLeft)
	newTemplate.Visible = true
	newButton.Text = text .. (time and formatText(time) or timeLeft)
	newTemplate.Name = "Template" .. tostring(index)

	newButton.Activated:Connect(function()
		if newButton.Text == "COLLECTED" then
			return
		end

		local collected = rewardFunction:InvokeServer("TryToClaim", index)
		if collected then
			newButton.Text = "COLLECTED"
		end
	end)

	task.spawn(function()
		for i = time or 0, 0, -1 do
			if not newTemplate then
				return
			end

			time = tonumber(i)
			newButton.Text = text .. (time and formatText(time) or timeLeft)
			task.wait(1)
		end

		if not newTemplate then
			return
		end

		newButton.Text = text .. "READY TO CLAIM"
	end)

	return newTemplate
end

-- Configura a interface atualizada para o jogador poder interagir com ela
local function configureUI()
	local informations = rewardFunction:InvokeServer("TimeLeft")

	for _, template in pairs(frame:GetChildren()) do
		if template:IsA("Frame") and template.Name ~= "Template" then
			template:Destroy()
		end
	end

	local templates = {}
	for i = 1, #rewards do
		local text = tostring(rewards[i]) .. "$ - "
		table.insert(templates, createButton(template, text, informations[i], i))
	end

	for _, template in pairs(templates) do
		template.Parent = frame
	end
end

button.Activated:Connect(function()
	if buttonClosed then
		-- Open the frame
		buttonClosed = not buttonClosed
		button.Text = "CLOSE INTERFACE"
		button.BackgroundColor3 = button:GetAttribute("OpenColor")
		openTween:Play()
		task.spawn(configureUI)
	else
		-- Close the frame
		buttonClosed = not buttonClosed
		button.Text = "OPEN INTERFACE"
		button.BackgroundColor3 = button:GetAttribute("ClosedColor")
		closeTween:Play()
	end
end)
