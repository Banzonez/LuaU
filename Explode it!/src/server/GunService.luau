local gunModule = {}

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")
local RechargeEvent = ReplicatedStorage:WaitForChild("RechargeEvent")

-- PARÂMETROS
local params = {}

local debounce = {}
local dbTime = 0.35

local GUN_NAMES = {
	Gun = "Gun",
}

local AMMOS_TYPES = {
	"Munition",
	"Bomb",
}

local DEFAULT_AMMOS = {
	Gun = {
		[AMMOS_TYPES[1]] = 8,
		[AMMOS_TYPES[2]] = 1,
	},
}

local SHOT_DISTANCE = 1000

-- PARÂMETROS DE RAYCAST
local function newParams()
	local raycastParams = RaycastParams.new()
	raycastParams.IgnoreWater = true
	raycastParams.RespectCanCollide = true
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	return raycastParams
end

-- CRIA UM RAIO QUE MOSTRA O TIRO
local function debug(origin, finalPoint)
	local delta = finalPoint - origin
	if delta.Magnitude < 0.001 then
		return
	end

	local debugPart = Instance.new("Part")
	debugPart.Size = Vector3.new(0.1, 0.1, delta.Magnitude)
	debugPart.CFrame = CFrame.lookAt(origin + delta / 2, finalPoint)
	debugPart.Anchored = true
	debugPart.CanCollide = false
	debugPart.CanTouch = false
	debugPart.CanQuery = false
	debugPart.Transparency = 0.8
	debugPart.Color = Color3.new(0.741176, 0.580392, 0.05098)
	debugPart.Parent = workspace
	Debris:AddItem(debugPart, 0.3)
end

-- GERENCIA A MUNIÇÃO
local function setMunition(gun, rechargeGun: boolean?, munitionNumber: number?)
	local munitionType = gun:GetAttribute("MunitionType") or AMMOS_TYPES[1]
	munitionType = munitionNumber and AMMOS_TYPES[munitionNumber] or munitionType

	gun:SetAttribute("MunitionType", munitionType)

	local DEFAULT_AMMO = DEFAULT_AMMOS[gun.Name][munitionType]
	gun:SetAttribute("MaxMunition", DEFAULT_AMMO)

	local ammos = gun:GetAttribute("Munition")
	local newAmmo = (rechargeGun and DEFAULT_AMMO)
		or (not ammos and DEFAULT_AMMO - 1)
		or (ammos <= 0 and DEFAULT_AMMO)
		or ammos - 1
	gun:SetAttribute("Munition", newAmmo)

	return newAmmo ~= DEFAULT_AMMO, munitionType
end

-- Explode os blocos e os joga para longe
local function explodeBlocks(rayResult: RaycastResult) end

-- Da dano no inimigo
local function applyDamage(rayResult: RaycastResult)
	local character = rayResult.Instance:FindFirstAncestorWhichIsA("Model")
	local hum = character and character:FindFirstChildWhichIsA("Humanoid")
	if hum then
		hum:TakeDamage(15)
	end
end

-- CALCULA DEBOUNCE, ACERTO, E CHAMA AS OUTRAS FUNÇÕES
FireEvent.OnServerEvent:Connect(function(player, MouseRay)
	if debounce[player] and (DateTime.now().UnixTimestampMillis - debounce[player]) < dbTime then
		return
	end
	debounce[player] = DateTime.now().UnixTimestampMillis

	local char = player.Character
	local raycastParams = params[player] or newParams()
	params[player] = raycastParams
	raycastParams.FilterDescendantsInstances = { char }

	local gun

	for i, name in pairs(GUN_NAMES) do
		if char:FindFirstChild(name) then
			gun = char:FindFirstChild(name)
		end
	end

	if not gun then
		return
	end

	local canShoot, munitionType = setMunition(gun)
	if not canShoot then
		return
	end

	local mouseOrigin = MouseRay.Origin
	local mouseDirection = MouseRay.Direction
	local raycastResult = workspace:Raycast(mouseOrigin, mouseDirection * SHOT_DISTANCE, raycastParams)
	local aimPoint = if raycastResult then raycastResult.Position else mouseOrigin + mouseDirection * SHOT_DISTANCE
	local rayOrigin = gun.Handle.Muzzle.WorldPosition
	local displacement = aimPoint - rayOrigin
	local rayResult = workspace:Raycast(rayOrigin, displacement, raycastParams)
	local finalPoint = if rayResult then rayResult.Position else aimPoint
	debug(rayOrigin, finalPoint)

	if not rayResult then
		return
	end

	if munitionType == AMMOS_TYPES[1] then
		applyDamage(rayResult)
	elseif munitionType == AMMOS_TYPES[2] then
		explodeBlocks(rayResult)
	end
end)

RechargeEvent.OnServerEvent:Connect(function(player: Player, munitionNumber)
	local char = player.Character
	local equippedGun = char and char:FindFirstChildWhichIsA("Tool")
	if equippedGun then
		setMunition(equippedGun, true, munitionNumber)
	end
end)

-- LIMPA CACHE
Players.PlayerRemoving:Connect(function(player: Player)
	params[player] = nil
end)

return gunModule
