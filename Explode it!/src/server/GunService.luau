local gunModule = {}

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")
local RechargeEvent = ReplicatedStorage:WaitForChild("RechargeEvent")

-- PARÂMETROS
local params = {}

local debounce = {}
local dbTime = 0.35 * 1000 -- O debounce é feito em milisegundos, por isso o * 1000

local GUN_NAMES = {
	Gun = "Gun",
}

local Ammos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AMMOS"))
local AMMOS_TYPES = Ammos[1]
local DEFAULT_AMMOS = Ammos[2]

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

	local munitionName = "Munition" .. munitionType
	local ammos = gun:GetAttribute(munitionName)
	local newAmmo = (rechargeGun and DEFAULT_AMMO) -- Recarrega
		or (munitionNumber and (ammos or DEFAULT_AMMO)) -- Troca a munição sem tirar ou recarregar nada
		or (not ammos and DEFAULT_AMMO - 1) -- Configuração inicial
		or (ammos <= 0 and DEFAULT_AMMO) -- Recarregamento por click normal para facilitar ao jogador.
		or ammos - 1 -- Diminuição normal de munição
	gun:SetAttribute(munitionName, newAmmo)

	return newAmmo ~= DEFAULT_AMMO, munitionType
end

-- Explode os blocos e os joga para longe
-- AINDA EM DESENVOLVIMENTO
local function explodeBlocks(rayResult: RaycastResult) end

-- Da dano no inimigo
local function applyDamage(rayResult: RaycastResult)
	local character = rayResult.Instance:FindFirstAncestorWhichIsA("Model")
	local hum = character and character:FindFirstChildWhichIsA("Humanoid")
	if hum and hum.Health > 0 then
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
	local Humanoid = char:FindFirstChildWhichIsA("Humanoid")
	if Humanoid and Humanoid.Health <= 0 then
		return
	end

	local raycastParams = params[player] or newParams()
	params[player] = raycastParams
	raycastParams.FilterDescendantsInstances = { char }

	local gun

	-- Verificação extra para ter certeza se a arma está na mão
	for i, name in pairs(GUN_NAMES) do
		if char:FindFirstChild(name) then
			gun = char:FindFirstChild(name)
		end
	end

	if not gun then
		return
	end

	-- Aqui o canShoot detecta se foi um recarregamento.
	local canShoot, munitionType = setMunition(gun)
	if not canShoot then
		return
	end

	local mouseOrigin = MouseRay.Origin
	local mouseDirection = MouseRay.Direction
	local raycastResult = workspace:Raycast(mouseOrigin, mouseDirection * SHOT_DISTANCE, raycastParams)
	local aimPoint = if raycastResult then raycastResult.Position else mouseOrigin + mouseDirection * SHOT_DISTANCE
	local rayOrigin = gun.Handle.Muzzle.WorldPosition
	local delta = aimPoint - rayOrigin
	local rayResult = workspace:Raycast(rayOrigin, delta, raycastParams)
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

RechargeEvent.OnServerEvent:Connect(function(player: Player, munitionNumber: number?)
	local char = player.Character
	local equippedGun = char and char:FindFirstChildWhichIsA("Tool")
	if equippedGun then
		setMunition(equippedGun, not munitionNumber, munitionNumber)
	end
end)

-- LIMPA CACHE
Players.PlayerRemoving:Connect(function(player: Player)
	params[player] = nil
end)

return gunModule
