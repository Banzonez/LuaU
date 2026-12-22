local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")
local RechargeEvent = ReplicatedStorage:WaitForChild("RechargeEvent")
local giveGunEvent = ServerScriptService:WaitForChild("GiveGun")

-- PARAMETERS
local projectiles = {}

local debounce = {}
local SHOT_COOLDOWN = 0.35

local REQUEST_COOLDOWN = 0.15
local lastRechargeRequest = {}
local PROJECTILE_SPEED = 350

local GUN_NAMES = {
	"Gun",
	"RocketLauncher",
}

local Ammos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AMMOS"))
local AMMOS_TYPES = Ammos[1]
local DEFAULT_AMMOS = Ammos[2]
local RELOAD_TIME = Ammos[3]

local SHOT_DISTANCE = 1000

local EXPLOSION_RADIUS = 2
local EXPLOSION_SPEED = 45
local EXPLOSION_LIFT = 25

local overlapParams = OverlapParams.new()
overlapParams.RespectCanCollide = true

-- RAYCAST PARAMETERS
local function newParams()
	local raycastParams = RaycastParams.new()
	raycastParams.IgnoreWater = true
	raycastParams.RespectCanCollide = false
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	return raycastParams
end

local function findPlayerGun(char)
	for index, name in ipairs(GUN_NAMES) do
		local gun = char:FindFirstChild(name)
		if gun and gun:IsA("Tool") then
			return gun, index
		end
	end
	return nil
end

local function changeGun(index, gun, player, char)
	if gun.Name ~= GUN_NAMES[index] then
		local template = ServerStorage:FindFirstChild(GUN_NAMES[index])
		local newGun = giveGunEvent:Invoke(char, template)
		if not newGun then
			return
		end

		gun:Destroy()
		gun = newGun
	end

	local munitionType = AMMOS_TYPES[index]
	local munitionName = "Munition" .. munitionType
	local maxAmmo = DEFAULT_AMMOS[gun.Name]
	if player:GetAttribute(munitionName) == nil then
		player:SetAttribute(munitionName, maxAmmo)
	end

	player:SetAttribute("MunitionType", munitionType)
	player:SetAttribute("MaxMunition", maxAmmo)
end

local function reloadGun(player, char, gun, munitionName)
	local maxAmmo = DEFAULT_AMMOS[gun.Name]
	if player:GetAttribute("Reloading") or player:GetAttribute(munitionName) == maxAmmo then
		return
	end

	player:SetAttribute("Reloading", true)
	task.delay(RELOAD_TIME[gun.Name], function()
		-- A reload from before respawn should not change the ammo afterward.
		if player.Parent ~= Players or player.Character ~= char then
			return
		end

		local humanoid = char:FindFirstChildWhichIsA("Humanoid")
		if
			humanoid
			and humanoid.Health > 0
			and (gun.Parent == char or gun.Parent == player:FindFirstChildOfClass("Backpack"))
		then
			player:SetAttribute(munitionName, maxAmmo)
		end
		player:SetAttribute("Reloading", false)
	end)
end

local function canExplodeThis(instance: Instance)
	local current = instance
	local canExplode = false
	while current and not canExplode and current ~= workspace do
		if current:HasTag("Explodible") then
			canExplode = true
		else
			current = current.Parent
		end
	end

	return canExplode
end

-- Blows up the blocks and sends them flying.
local function explodeBlocks(position: Vector3)
	local partsInRadius = workspace:GetPartBoundsInRadius(position, EXPLOSION_RADIUS, overlapParams)
	local partsToExplode = {}

	-- Unanchors the parts before the blast so the impulse can move them.
	for _, part in pairs(partsInRadius) do
		if part:IsA("BasePart") and canExplodeThis(part) then
			part.Anchored = false
			table.insert(partsToExplode, part)
		end
	end

	local pushed = {}
	for _, part in ipairs(partsToExplode) do
		local root = part.AssemblyRootPart
		if root and not pushed[root] and math.isfinite(root.AssemblyMass) then
			pushed[root] = true
			local offset = root.AssemblyCenterOfMass - position
			local outward = if offset.Magnitude > 0 then offset.Unit * EXPLOSION_SPEED else Vector3.zero
			local velocity = outward + Vector3.yAxis * EXPLOSION_LIFT
			root:ApplyImpulse(velocity * root.AssemblyMass)
		end
	end
end

-- Deals damage to the enemy.
local function applyDamage(rayResult: RaycastResult)
	local current = rayResult.Instance.Parent
	while current and current ~= workspace do
		local humanoid = current:IsA("Model") and current:FindFirstChildWhichIsA("Humanoid")
		if humanoid then
			if humanoid.Health > 0 then
				humanoid:TakeDamage(15)
			end
			return
		end
		current = current.Parent
	end
end

local function isFiniteVector3(value: Vector3): boolean
	return math.isfinite(value.X) and math.isfinite(value.Y) and math.isfinite(value.Z)
end

local function launchProjectile(template, origin, direction, index, raycastParams)
	local projectile = template:Clone()
	local pivot = projectile:GetPivot()
	local modelForward = pivot.LookVector
	local tipOffset = 0
	for _, part in ipairs(projectile:GetDescendants()) do
		if part:IsA("BasePart") then
			-- Measures the distance from the projectile tip to its pivot.
			local axis = part.CFrame:VectorToObjectSpace(modelForward)
			local halfSize = part.Size / 2
			local extent = math.abs(axis.X) * halfSize.X + math.abs(axis.Y) * halfSize.Y + math.abs(axis.Z) * halfSize.Z
			tipOffset = math.max(tipOffset, (part.Position - pivot.Position):Dot(modelForward) + extent)

			part.Transparency = 0
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
		end
	end

	local up = if math.abs(direction.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	local rotation = CFrame.lookAlong(Vector3.zero, direction, up)

	-- Collision follows the tip. The model's pivot sits behind it.
	projectile:PivotTo(CFrame.new(origin - direction * tipOffset) * rotation)
	projectiles[projectile] = {
		position = origin,
		direction = direction,
		rotation = rotation,
		tipOffset = tipOffset,
		remaining = SHOT_DISTANCE,
		params = raycastParams,
		index = index,
	}
	projectile.Parent = workspace
end

local function getLivingCharacter(player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
	if humanoid and humanoid.Health > 0 then
		return char
	end
	return nil
end

-- CHECKS THE DEBOUNCE, DETERMINES THE HIT, AND CALLS THE OTHER FUNCTIONS
FireEvent.OnServerEvent:Connect(function(player, mouseRay)
	local now = time()
	if
		player:GetAttribute("Reloading")
		or (debounce[player] and now - debounce[player] < SHOT_COOLDOWN)
		or typeof(mouseRay) ~= "Ray"
	then
		return
	end

	local char = getLivingCharacter(player)
	if not char then
		return
	end

	local gun, index = findPlayerGun(char)
	local handle = gun and gun:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	local template = gun and gun:FindFirstChild("Munition")
	if not muzzle or not muzzle:IsA("Attachment") or not template or not template:IsA("Model") then
		return
	end

	local origin = muzzle.WorldPosition
	local mouseOrigin = mouseRay.Origin
	local mouseDirection = mouseRay.Direction
	local length = mouseDirection.Magnitude
	if
		not isFiniteVector3(mouseOrigin)
		or not isFiniteVector3(mouseDirection)
		or not math.isfinite(length)
		or length == 0
		or (mouseOrigin - origin).Magnitude > 100
	then
		return
	end

	local raycastParams = newParams()
	raycastParams.FilterDescendantsInstances = { char }
	local cameraDt = mouseDirection.Unit * SHOT_DISTANCE
	local cameraHit = workspace:Raycast(mouseOrigin, cameraDt, raycastParams)
	local aimPoint = if cameraHit then cameraHit.Position else mouseOrigin + cameraDt
	local delta = aimPoint - origin
	if delta.Magnitude == 0 then
		return
	end

	local munitionName = "Munition" .. AMMOS_TYPES[index]
	local ammo = player:GetAttribute(munitionName) or DEFAULT_AMMOS[gun.Name]
	if ammo <= 0 then
		reloadGun(player, char, gun, munitionName)
		return
	end

	debounce[player] = now
	player:SetAttribute(munitionName, ammo - 1)

	launchProjectile(template, origin, delta.Unit, index, raycastParams)
	FireEvent:FireClient(player, gun)

	local sound = gun:FindFirstChildWhichIsA("Sound")
	if sound then
		sound:Play()
	end
end)

-- Handles both reloading and switching ammo (and weapons).
RechargeEvent.OnServerEvent:Connect(function(player, munitionNumber)
	if player:GetAttribute("Reloading") then
		return
	end

	local char = getLivingCharacter(player)
	if not char then
		return
	end

	local gun, index = findPlayerGun(char)
	if not gun then
		return
	end

	local now = time()
	if lastRechargeRequest[player] and now - lastRechargeRequest[player] < REQUEST_COOLDOWN then
		return
	end
	lastRechargeRequest[player] = now

	if munitionNumber == nil then
		reloadGun(player, char, gun, "Munition" .. AMMOS_TYPES[index])
	elseif typeof(munitionNumber) == "number" and AMMOS_TYPES[munitionNumber] then
		changeGun(munitionNumber, gun, player, char)
	end
end)

RunService.Heartbeat:Connect(function(dt)
	for model, projectile in pairs(projectiles) do
		if not model.Parent then
			projectiles[model] = nil
			continue
		end

		local step = math.min(PROJECTILE_SPEED * dt, projectile.remaining)
		local movement = projectile.direction * step
		local hit = workspace:Raycast(projectile.position, movement, projectile.params)

		projectile.remaining -= step
		if hit or projectile.remaining <= 0 then
			projectiles[model] = nil
			model:Destroy()
			if hit then
				if projectile.index == 1 then
					applyDamage(hit)
				else
					explodeBlocks(hit.Position)
				end
			end
			continue
		end

		projectile.position += movement
		model:PivotTo(
			CFrame.new(projectile.position - projectile.direction * projectile.tipOffset) * projectile.rotation
		)
	end
end)

-- CLEARS THE CACHE
Players.PlayerRemoving:Connect(function(player)
	debounce[player] = nil
	lastRechargeRequest[player] = nil
end)

return {}
