--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local CombatUtil = require(script.Parent.Parent.Utils.CombatUtil)
local CombatService = require(script.Parent.CombatService)
local CombatSetup = require(script.Parent.CombatSetup)
local StateHandler = require(script.Parent.CombatStateHandler)

local MAX_PER_PLAYER = 3
local MAX_TOTAL = 12
local SPAWN_COOLDOWN = 1
local NPC_LIFETIME = 180
local NPC_UPDATE_INTERVAL = 0.2
local ATTACK_PAUSE = 0.7

type npcData = {
	owner: Player,
	mode: string,
	humanoid: Humanoid,
	root: BasePart,
	expiresAt: number,
	nextAttackAt: number,
}

local npcs: { [Model]: npcData } = {}
local lastSpawn: { [Player]: number } = {}
local nextUpdateAt = 0
local initialized = false
local npcHandler = {}

local function removeNpc(model: Model)
	npcs[model] = nil
	StateHandler.removeCharacter(model)
	model:Destroy()
end

local function playIdle(humanoid: Humanoid, styleName: string)
	local idle = CombatUtil.getAnimation(styleName, "Idle", humanoid.RigType)

	if not idle then
		return
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")

	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local success, track = pcall(function()
		return (animator :: Animator):LoadAnimation(idle)
	end)

	if not success then
		warn("Could not load the training dummy's idle animation: " .. tostring(track))
		return
	end

	track.Priority = Enum.AnimationPriority.Idle
	track.Looped = true
	track:Play()
end

local function clearPlayerNpcs(player: Player)
	for model, npc in pairs(npcs) do
		if npc.owner == player then
			removeNpc(model)
		end
	end
end

local function spawnNpc(player: Player, mode: string)
	if mode == "Clear" then
		clearPlayerNpcs(player)
		return
	end

	if mode ~= "Block" and mode ~= "Attack" and mode ~= "Mixed" then
		return
	end

	local now = os.clock()
	local previousSpawn = lastSpawn[player]

	if previousSpawn and now - previousSpawn < SPAWN_COOLDOWN then
		return
	end

	lastSpawn[player] = now

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	if not root or not root:IsA("BasePart") then
		return
	end

	local npcCount, playerCount = 0, 0

	for _, npc in pairs(npcs) do
		npcCount += 1

		if npc.owner == player then
			playerCount += 1
		end
	end

	if playerCount >= MAX_PER_PLAYER or npcCount >= MAX_TOTAL then
		return
	end

	local template = ServerStorage:FindFirstChild("CombatNpc")

	if not template or not template:IsA("Model") or not template.Archivable then
		return
	end

	local model = template:Clone()
	model.Name = mode .. " Dummy"
	model:SetAttribute("TrainingOwner", player.UserId)

	for _, instance in ipairs(model:GetDescendants()) do
		if instance:IsA("LuaSourceContainer") then
			instance:Destroy()
		elseif instance:IsA("BasePart") then
			instance.Anchored = false
		end
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local npcRoot = model:FindFirstChild("HumanoidRootPart")

	if not humanoid or not npcRoot or not npcRoot:IsA("BasePart") then
		model:Destroy()

		return
	end

	model.PrimaryPart = npcRoot

	local position = root.Position + root.CFrame.LookVector * 9 + root.CFrame.RightVector * (playerCount - 1) * 4
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: Model }
	params.RespectCanCollide = true

	local ground = workspace:Raycast(position + Vector3.new(0, 15, 0), Vector3.new(0, -60, 0), params)

	if not ground then
		model:Destroy()

		return
	end

	position = ground.Position + Vector3.new(0, humanoid.HipHeight + npcRoot.Size.Y / 2, 0)

	model:PivotTo(CFrame.lookAt(position, Vector3.new(root.Position.X, position.Y, root.Position.Z)))

	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	overlap.RespectCanCollide = true

	local center = CFrame.new(position + Vector3.yAxis)
	local parts = workspace:GetPartBoundsInBox(center, Vector3.new(4, 3, 4), overlap)

	if #parts > 0 then
		model:Destroy()

		return
	end

	humanoid.Health = humanoid.MaxHealth
	model.Parent = workspace

	if npcRoot:CanSetNetworkOwnership() then
		npcRoot:SetNetworkOwner(nil)
	end

	npcs[model] = {
		owner = player,
		mode = mode,
		humanoid = humanoid,
		root = npcRoot,
		expiresAt = now + NPC_LIFETIME,
		nextAttackAt = 0,
	}

	local object = CombatSetup.createCharacterObj(model)

	playIdle(humanoid, object.Style.StyleName)

	model.Destroying:Connect(function()
		npcs[model] = nil
		StateHandler.removeCharacter(model)
	end)
end

local function getTrainingTarget(owner: Player, root: BasePart): BasePart?
	local character = owner.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local target = character and character:FindFirstChild("HumanoidRootPart")

	if not humanoid or humanoid.Health <= 0 or not target or not target:IsA("BasePart") then
		return nil
	end

	if (target.Position - root.Position).Magnitude > 60 then
		return nil
	end

	return target
end

function npcHandler.init()
	if initialized then
		return
	end

	initialized = true

	CombatService.setNpcRequest(spawnNpc)

	Players.PlayerRemoving:Connect(function(player: Player)
		clearPlayerNpcs(player)
		lastSpawn[player] = nil
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()

		if now < nextUpdateAt then
			return
		end

		nextUpdateAt = now + NPC_UPDATE_INTERVAL

		for model, npc in pairs(npcs) do
			local expired = npc.mode ~= "Attack" and now >= npc.expiresAt

			if not model.Parent or npc.humanoid.Health <= 0 or expired then
				removeNpc(model)
				continue
			end

			if npc.mode == "Attack" then
				if now >= npc.nextAttackAt and CombatService.tryAttack(model) then
					npc.nextAttackAt = StateHandler.getCharacterState(model).stateExpiresAt + ATTACK_PAUSE
				end

				if npc.nextAttackAt > now then
					nextUpdateAt = math.min(nextUpdateAt, npc.nextAttackAt)
				end

				continue
			end

			local target = getTrainingTarget(npc.owner, npc.root)
			local state = StateHandler.getCharacterState(model)

			if target and (state.State == "Idle" or state.State == "Blocking") then
				local position = npc.root.Position
				local blocking = npc.mode == "Block" or math.floor(now * 2) % 3 == 0

				CombatService.setBlocking(model, blocking)

				if not blocking and (target.Position - position).Magnitude <= 4 then
					CombatService.tryAttack(model)
				end
			elseif not target then
				CombatService.setBlocking(model, false)
			end
		end
	end)
end

return npcHandler
