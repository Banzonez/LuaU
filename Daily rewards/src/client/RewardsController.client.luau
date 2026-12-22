local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local rewardFunction: RemoteFunction = ReplicatedStorage:WaitForChild("RewardFunction")
local rewards = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rewards"))

-- Formats the time remaining as 0:00:00:00 or 00:00:00.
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

	return timeText
end

-- One timer each time the menu opens. It stops when the menu closes.
local function configureUI(frame, template, isOpen)
	local buttons = {}
	local weekEndsAt = 0
	local serverTime = 0
	local receivedAt = os.clock()

	local function getTime()
		return serverTime + (os.clock() - receivedAt)
	end

	local function createButton(index, status)
		local newTemplate = template:Clone()
		local newButton = newTemplate.TextButton
		local text = tostring(rewards[index]) .. "$ - "
		local collecting = false
		local buttonWeek = weekEndsAt

		newTemplate.Name = "Template" .. tostring(index)
		newTemplate.Visible = true
		newTemplate.Parent = frame

		local function updateButton(now)
			local remaining = if typeof(status) == "number" then status - now else 0
			newButton.Interactable = status ~= "COLLECTED" and remaining <= 0 and not collecting and now < buttonWeek

			if status == "COLLECTED" then
				newButton.Text = text .. "COLLECTED"
			elseif remaining > 0 then
				newButton.Text = text .. formatText(remaining)
			else
				newButton.Text = text .. "READY TO CLAIM"
			end
		end

		newButton.Activated:Connect(function()
			if not isOpen() or not newButton.Interactable or getTime() >= buttonWeek then
				return
			end

			collecting = true
			newButton.Interactable = false
			local ok, collected = pcall(rewardFunction.InvokeServer, rewardFunction, "TryToClaim", index, buttonWeek)

			if not isOpen() or not newTemplate.Parent then
				return
			end

			if ok and collected == true then
				status = "COLLECTED"
				collecting = false
				updateButton(getTime())
			else
				-- Checks the saved state if the claim response was lost.
				weekEndsAt = 0
			end
		end)

		updateButton(getTime())
		return updateButton
	end

	while isOpen() do
		local now = getTime()

		if now >= weekEndsAt then
			for _, child in ipairs(frame:GetChildren()) do
				if child:IsA("Frame") and child.Name:match("^Template%d+$") then
					child:Destroy()
				end
			end
			table.clear(buttons)

			local ok, informations, newWeekEndsAt, serverNow =
				pcall(rewardFunction.InvokeServer, rewardFunction, "TimeLeft")
			if not isOpen() then
				return
			end

			if ok and informations then
				serverTime = serverNow
				receivedAt = os.clock()
				weekEndsAt = newWeekEndsAt

				for i = 1, #rewards do
					buttons[i] = createButton(i, informations[i])
				end
			end
		else
			for _, updateButton in ipairs(buttons) do
				updateButton(now)
			end
		end

		task.wait(1)
	end
end

local function setupUI(screenGui)
	if screenGui.Name ~= "DailyRewards" or not screenGui:IsA("ScreenGui") then
		return
	end

	local frame = screenGui:WaitForChild("MainFrame")
	local button = screenGui:WaitForChild("OpenFrame")
	local template = frame:WaitForChild("Template")
	local UIScale = frame:WaitForChild("UIScale")
	local tweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	local closeTween = TweenService:Create(UIScale, tweenInfo, { Scale = 0 })
	local openTween = TweenService:Create(UIScale, tweenInfo, { Scale = 1 })
	local buttonClosed = button.BackgroundColor3 == button:GetAttribute("ClosedColor")
	local timesOpened = 0

	local function openFrame()
		timesOpened += 1
		local opened = timesOpened
		task.spawn(configureUI, frame, template, function()
			return not buttonClosed and opened == timesOpened and screenGui.Parent == playerGui
		end)
	end

	button.Activated:Connect(function()
		buttonClosed = not buttonClosed

		if not buttonClosed then
			button.Text = "CLOSE INTERFACE"
			button.BackgroundColor3 = button:GetAttribute("OpenColor")
			openTween:Play()
			openFrame()
		else
			button.Text = "OPEN INTERFACE"
			button.BackgroundColor3 = button:GetAttribute("ClosedColor")
			closeTween:Play()
		end
	end)

	if not buttonClosed then
		openFrame()
	end
end

playerGui.ChildAdded:Connect(setupUI)

-- Loads the UI last, after the parts it depends on are ready.
local screenGui = playerGui:FindFirstChild("DailyRewards")
if screenGui then
	setupUI(screenGui)
end