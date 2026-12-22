--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)

local POSITION_LIMIT = 1000000
local MAX_GUARD = 15
local GUARD_REGEN_DELAY = 2.5
local GUARD_REGEN_RATE = 2

type movementData = {
	walkSpeed: number,
	jumpPower: number,
	jumpHeight: number,
	autoRotate: boolean,
	jumpEnabled: boolean,
}

type movementCheck = {
	position: Vector3,
	updatedAt: number,
	allowance: number,
	authorized: number,
	blockedUntil: number,
	verticalCredit: number,
	authorizedUntil: number,
}

local playerStates: { [Player]: Types.PlayerCombatState } = {}
local characterStates: { [Model]: Types.PlayerCombatState } = {}
local movement: { [Model]: movementData } = {}
local pendingWalkSpeed: { [Model]: number? } = {}
local connections: { [Model]: { RBXScriptConnection } } = {}
local movementChecks: { [Model]: movementCheck } = {}
local lastActionId = 0
local initialized = false
local states = { changed = Instance.new("BindableEvent") }

local function createState(): Types.PlayerCombatState
	return {
		State = "Idle",
		actionId = 0,
		ClickCombo = 0,
		NextClickTime = 0,
		ComboExpiresAt = 0,
		LastUppercut = 0,
		AbilitiesCooldowns = {},
		nextDashTime = 0,
		guard = MAX_GUARD,
		guardRegenAt = 0,
		stateExpiresAt = 0,
		ultCharge = 0,
		ultExpiresAt = 0,
	}
end

local function saveMovement(humanoid: Humanoid): movementData
	return {
		walkSpeed = humanoid.WalkSpeed,
		jumpPower = humanoid.JumpPower,
		jumpHeight = humanoid.JumpHeight,
		autoRotate = humanoid.AutoRotate,
		jumpEnabled = humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping),
	}
end

local function updateMovement(character: Model, state: Types.CombatState, walkSpeed: number?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	local locked = state ~= "Idle"
	character:SetAttribute("CombatJumpLocked", locked)

	if not humanoid then
		pendingWalkSpeed[character] = if locked then walkSpeed else nil

		return
	end

	pendingWalkSpeed[character] = nil
	local saved = movement[character]

	if not saved then
		if not locked then
			return
		end

		saved = saveMovement(humanoid)
		movement[character] = saved
	end

	humanoid.Jump = false
	humanoid.JumpPower = if locked then 0 else saved.jumpPower
	humanoid.JumpHeight = if locked then 0 else saved.jumpHeight
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not locked and saved.jumpEnabled)
	humanoid.AutoRotate = if state == "Stunned" then false else saved.autoRotate
	humanoid.WalkSpeed = if state == "Idle" then saved.walkSpeed else (walkSpeed or 0)
	if not locked then
		movement[character] = nil
	end
end

function states.removeCharacter(character: Model)
	if not characterStates[character] then
		return
	end

	local removed = characterStates[character]
	updateMovement(character, "Idle")
	character:SetAttribute("CombatState", "Idle")
	character:SetAttribute("UltCharge", 0)
	character:SetAttribute("UltExpiresAt", 0)
	characterStates[character] = nil
	movementChecks[character] = nil
	local player = Players:GetPlayerFromCharacter(character)

	if player then
		playerStates[player] = nil
	end

	movement[character] = nil
	local characterConnections = connections[character]
	connections[character] = nil

	if characterConnections then
		for _, connection in ipairs(characterConnections) do
			connection:Disconnect()
		end
	end

	states.changed:Fire(character, "Removed", removed.actionId, removed)
end

function states.getCharacterState(character: Model): Types.PlayerCombatState
	local existing = characterStates[character]

	if existing then
		return existing
	end

	local player = Players:GetPlayerFromCharacter(character)
	local state = (player and playerStates[player]) or createState()

	lastActionId += 1
	state.actionId = lastActionId
	characterStates[character] = state

	if player then
		playerStates[player] = state
	end

	character:SetAttribute("CombatState", state.State)
	character:SetAttribute("CombatJumpLocked", false)

	local characterConnections = {}
	connections[character] = characterConnections
	table.insert(
		characterConnections,
		character.Destroying:Connect(function()
			states.removeCharacter(character)
		end)
	)

	local function attachHumanoid(humanoid: Humanoid)
		local previousHealth = humanoid.Health
		table.insert(
			characterConnections,
			humanoid.HealthChanged:Connect(function(health)
				if health < previousHealth then
					state.guardRegenAt = os.clock() + GUARD_REGEN_DELAY
				end
				previousHealth = health
			end)
		)

		if state.State ~= "Idle" then
			updateMovement(character, state.State, pendingWalkSpeed[character])
		end

		table.insert(
			characterConnections,
			humanoid.Died:Connect(function()
				states.removeCharacter(character)
			end)
		)
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if humanoid then
		attachHumanoid(humanoid)
	else
		local waiting: RBXScriptConnection?
		waiting = character.ChildAdded:Connect(function(child)
			if child:IsA("Humanoid") then
				if waiting then
					waiting:Disconnect()
				end

				attachHumanoid(child)
			end
		end)

		if waiting then
			table.insert(characterConnections, waiting)
		end
	end

	return state
end

function states.damageGuard(state: Types.PlayerCombatState, amount: number, guardBreak: boolean): boolean
	state.guard = if guardBreak then 0 else math.max(0, state.guard - amount)
	state.guardRegenAt = os.clock() + GUARD_REGEN_DELAY

	return state.guard == 0
end

function states.peekCharacterState(character: Model): Types.PlayerCombatState?
	return characterStates[character]
end

function states.resetCharacter(character: Model)
	states.removeCharacter(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if character.Parent and humanoid and humanoid.Health > 0 then
		states.getCharacterState(character)
	end
end

function states.authorizeMovement(character: Model, distance: number)
	local root = character:FindFirstChild("HumanoidRootPart")

	if not root or not root:IsA("BasePart") then
		return
	end

	local check = movementChecks[character]

	if not check then
		check = {
			position = root.Position,
			updatedAt = os.clock(),
			allowance = 0,
			authorized = 0,
			blockedUntil = 0,
			verticalCredit = 5,
			authorizedUntil = 0,
		}
		movementChecks[character] = check
	end

	check.authorized = math.min(300, check.authorized + math.max(0, distance))
	check.authorizedUntil = os.clock() + 1.5
end

function states.acceptTeleport(character: Model)
	movementChecks[character] = nil
	states.authorizeMovement(character, 0)
end

function states.validMovement(character: Model): boolean
	if not Players:GetPlayerFromCharacter(character) then
		return true
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if not root or not root:IsA("BasePart") or not humanoid then
		return false
	end

	local position = root.Position

	if
		not (
			math.abs(position.X) <= POSITION_LIMIT
			and math.abs(position.Y) <= POSITION_LIMIT
			and math.abs(position.Z) <= POSITION_LIMIT
		)
	then
		return false
	end

	local check = movementChecks[character]

	if not check then
		states.authorizeMovement(character, 0)

		return false
	end

	local now = os.clock()
	local elapsed = math.min(now - check.updatedAt, 0.5)
	local offset = position - check.position
	local horizontal = Vector3.new(offset.X, 0, offset.Z).Magnitude

	local walkSpeed = math.max(16, humanoid.WalkSpeed)
	local horizontalBudget = math.min(10, check.allowance + elapsed * walkSpeed * 1.5)

	if now > check.authorizedUntil then
		check.authorized = 0
	end

	local verticalBudget = math.min(10, check.verticalCredit + elapsed * 500)
	local extraDistance = check.authorized + 5

	if horizontal > horizontalBudget + extraDistance or math.abs(offset.Y) > verticalBudget + extraDistance then
		check.blockedUntil = now + 0.5
		root.CFrame = CFrame.new(check.position) * root.CFrame.Rotation
		root.AssemblyLinearVelocity = Vector3.zero
		check.updatedAt = now

		return false
	end

	check.authorized = math.max(0, check.authorized - math.max(0, horizontal - horizontalBudget))
	check.allowance = math.max(-5, horizontalBudget - horizontal)
	check.verticalCredit = math.max(-5, verticalBudget - math.abs(offset.Y))

	check.position = position
	check.updatedAt = now

	return now >= check.blockedUntil
end

function states:GetPlayerState(player: Player): Types.PlayerCombatState
	local character = player.Character

	if character then
		return states.getCharacterState(character)
	end

	local state = playerStates[player]

	if not state then
		state = createState()

		if player.Parent == Players then
			playerStates[player] = state
		end
	end

	return state
end

function states.setCharacterState(character: Model, state: Types.CombatState, duration: number?, walkSpeed: number?)
	if not character.Parent then
		return
	end

	local playerState = states.getCharacterState(character)

	playerState.State = state
	lastActionId += 1
	playerState.actionId = lastActionId
	playerState.stateExpiresAt = if duration and duration > 0 then os.clock() + duration else 0
	updateMovement(character, state, walkSpeed)
	character:SetAttribute("CombatState", state)
	states.changed:Fire(character, state, playerState.actionId)
end

function states:SetTemporaryState(player: Player, state: Types.CombatState, duration: number)
	local character = player.Character

	if character and player.Parent == Players then
		states.setCharacterState(character, state, duration)
	end
end

function states:StunHumanoid(humanoid: Humanoid, duration: number)
	local character = humanoid.Parent

	if not character or not character:IsA("Model") or humanoid.Health <= 0 or duration <= 0 then
		return
	end

	local state = states.getCharacterState(character)
	local remaining = if state.State == "Stunned" then state.stateExpiresAt - os.clock() else 0

	state.ClickCombo = 0
	state.ComboExpiresAt = 0
	states.setCharacterState(character, "Stunned", math.max(duration, remaining))
end

local function setupPlayer(player: Player)
	local function characterAdded(character: Model)
		playerStates[player] = createState()
		states.getCharacterState(character)
		states.acceptTeleport(character)
	end

	player.CharacterAdded:Connect(characterAdded)
	player.CharacterRemoving:Connect(function(character)
		states.removeCharacter(character)
	end)

	if player.Character then
		characterAdded(player.Character)
	end
end

function states.init()
	if initialized then
		return
	end

	initialized = true

	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		if player.Character then
			states.removeCharacter(player.Character)
		end

		playerStates[player] = nil
	end)

	RunService.Heartbeat:Connect(function()
		local currentTime = os.clock()
		local serverTime = workspace:GetServerTimeNow()

		for character, state in pairs(characterStates) do
			states.validMovement(character)

			if state.guard < MAX_GUARD and currentTime > state.guardRegenAt then
				state.guard = math.min(MAX_GUARD, state.guard + (currentTime - state.guardRegenAt) * GUARD_REGEN_RATE)
				state.guardRegenAt = currentTime
			end

			if state.State ~= "Idle" and state.stateExpiresAt > 0 and currentTime >= state.stateExpiresAt then
				states.setCharacterState(character, "Idle")
			end

			if state.ultExpiresAt > 0 and serverTime >= state.ultExpiresAt then
				state.ultExpiresAt = 0
				character:SetAttribute("UltExpiresAt", 0)
			end
		end
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		setupPlayer(player)
	end
end

return states
