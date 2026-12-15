local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local FireEvent = ReplicatedStorage:WaitForChild("FireEvent")
local RechargeEvent = ReplicatedStorage:WaitForChild("RechargeEvent")
local giveGunEvent = ServerScriptService:WaitForChild("GiveGun")

-- PARÂMETROS
local params = {}

local debounce = {}
local dbTime = 0.35 * 1000 -- O debounce é feito em milisegundos, por isso o * 1000

local GUN_NAMES = {
	"Gun",
	"RocketLauncher",
}

local Ammos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AMMOS"))
local AMMOS_TYPES = Ammos[1]
local DEFAULT_AMMOS = Ammos[2]
local RELOAD_TIME = Ammos[3]

local SHOT_DISTANCE = 1000

local ExplosionArea = Vector3.new(2, 2, 2)

local randomGenerator = Random.new()

local overlapParams = OverlapParams.new()
overlapParams.RespectCanCollide = true

-- PARÂMETROS DE RAYCAST
local function newParams()
	local raycastParams = RaycastParams.new()
	raycastParams.IgnoreWater = true
	raycastParams.RespectCanCollide = false
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	return raycastParams
end

local function switchGuns(oldGun, newGun, char, player)
	giveGunEvent:Fire(char, newGun, nil, player)
	oldGun:Destroy()
end

local function findPlayerGun(char)
	local gun

	for i, name in pairs(GUN_NAMES) do
		local possibleGun = char:FindFirstChild(name)
		if possibleGun then
			gun = possibleGun
			break
		end
	end

	return gun
end

local function changeGun(munitionNumber, gun, player)
	local newGun = ServerStorage:FindFirstChild(GUN_NAMES[munitionNumber])
	switchGuns(gun, newGun, gun.Parent, player)
	task.wait()
	gun = findPlayerGun(player.Character)
end

local function canChangeMunition(munitionNumber, player)
	return munitionNumber and (typeof(munitionNumber) ~= "number" or #AMMOS_TYPES < munitionNumber)
		or not player.Character
end

local function setNewMunition(rechargeGun, DEFAULT_AMMO, munitionNumber, ammos, player, munitionName)
	local newAmmo = (rechargeGun and DEFAULT_AMMO) -- Recarrega
		or (munitionNumber and (ammos or DEFAULT_AMMO)) -- Troca a munição sem tirar ou recarregar nada
		or (not ammos and DEFAULT_AMMO - 1) -- Configuração inicial
		or (ammos <= 0 and DEFAULT_AMMO) -- Recarregamento por click normal para facilitar ao jogador.
		or ammos - 1 -- Diminuição normal de munição
	player:SetAttribute(munitionName, newAmmo)

	return newAmmo
end

-- GERENCIA A MUNIÇÃO
local function setMunition(player, gun, rechargeGun: boolean?, munitionNumber: number?)
	if not canChangeMunition(munitionNumber, player) then
		return
	end

	local munitionType = player:GetAttribute("MunitionType") or AMMOS_TYPES[1]
	munitionType = munitionNumber and AMMOS_TYPES[munitionNumber] or munitionType

	-- Troca a arma
	if munitionNumber and gun.Name ~= GUN_NAMES[munitionNumber] then
		changeGun(gun, gun.Parent, player)
	end

	-- Define os novos valores apenas ao trocar de arma, ou estar inicializando a arma
	local DEFAULT_AMMO = DEFAULT_AMMOS[gun.Name]
	if player:GetAttribute("MunitionType") ~= munitionType then
		player:SetAttribute("MunitionType", munitionType)
		player:SetAttribute("MaxMunition", DEFAULT_AMMO)
	end

	local munitionName = "Munition" .. munitionType
	local ammos = player:GetAttribute(munitionName)
	local newAmmo = setNewMunition(rechargeGun, DEFAULT_AMMO, munitionNumber, ammos, player, munitionName)

	-- Delay de recarregamento
	if (rechargeGun and DEFAULT_AMMO) or ammos == DEFAULT_AMMO then
		local timeToReload = RELOAD_TIME[gun.Name]
		player:SetAttribute("Reloading", true)

		task.delay(timeToReload, function()
			player:SetAttribute("Reloading", false)
		end)
	end

	return newAmmo ~= DEFAULT_AMMO, munitionType
end

local function Impulse(multiplier): Vector3
	local x = randomGenerator:NextInteger(-30, 30)
	local y = randomGenerator:NextInteger(-5, 25)
	local z = randomGenerator:NextInteger(-30, 30)
	multiplier = multiplier or 1

	local impulse = Vector3.new(x, y, z) * multiplier

	return impulse
end

-- Explode os blocos e os joga para longe
local function explodeBlocks(rayResult: RaycastResult)
	-- Verifica se teve colisão com objeto
	local instance = rayResult.Instance
	if not instance then
		return
	end

	-- Verifica se pode explodir
	local parent = instance
	local canDestroy = false

	-- Se um ancestral for explodível significa que tudo é explodível.
	while parent ~= workspace do
		if parent:HasTag("Explodible") then
			canDestroy = true
			break
		end

		parent = parent.Parent
	end

	if not canDestroy then
		return
	end

	local partsToExplode = workspace:GetPartBoundsInBox(CFrame.new(rayResult.Position), ExplosionArea, overlapParams)

	for _, part in pairs(partsToExplode) do
		part.Anchored = false
	end

	for _, part in pairs(partsToExplode) do
		part:ApplyImpulse(Impulse())
	end
end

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
	if
		(debounce[player] and (DateTime.now().UnixTimestampMillis - debounce[player]) < dbTime)
		or player:GetAttribute("Reloading")
		or typeof(MouseRay) ~= "Ray"
		or MouseRay.Direction.Magnitude > math.huge
		or MouseRay.Direction.Magnitude == 0
	then
		return
	end

	local char = player.Character
	local Humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
	if not Humanoid or Humanoid.Health <= 0 then
		return
	end

	local raycastParams = params[player] or newParams()
	raycastParams.FilterDescendantsInstances = { char }
	params[player] = raycastParams

	-- Verificação extra para ter certeza se a arma está na mão
	local gun = findPlayerGun(char)
	local muzzle = gun and gun.Handle:FindFirstChild("Muzzle")

	if not gun or not muzzle or not gun["Handle"] then
		return
	end

	-- Aplica o debounce depois de verificar se realmente pode atirar.
	debounce[player] = DateTime.now().UnixTimestampMillis

	-- Aqui o canShoot detecta se foi um recarregamento.
	local canShoot, munitionType = setMunition(player, gun)
	if not canShoot then
		return
	end

	-- Raycast do mouse
	local mouseOrigin = MouseRay.Origin
	local mouseDirection = MouseRay.Direction
	local raycastResult = workspace:Raycast(mouseOrigin, mouseDirection * SHOT_DISTANCE, raycastParams)
	local aimPoint = if raycastResult then raycastResult.Position else mouseOrigin + mouseDirection * SHOT_DISTANCE

	-- Raycast da arma até o alvo
	local rayOrigin = muzzle.WorldPosition
	local delta = aimPoint - rayOrigin
	local rayResult = workspace:Raycast(rayOrigin, delta, raycastParams)
	local finalPoint = if rayResult then rayResult.Position else aimPoint

	-- Efeitos
	FireEvent:FireClient(player, rayOrigin, finalPoint)
	if gun:FindFirstChild("Sound") then
		gun.Sound:Play()
	end

	if not rayResult then
		return
	end

	if munitionType == AMMOS_TYPES[1] then
		applyDamage(rayResult)
	elseif munitionType == AMMOS_TYPES[2] then
		explodeBlocks(rayResult)
	end
end)

-- Serve tanto para recarregar, tanto para trocar munição (e arma)
RechargeEvent.OnServerEvent:Connect(function(player: Player, munitionNumber: number?)
	local char = player.Character
	local equippedGun = char and findPlayerGun(char)
	if equippedGun and not player:GetAttribute("Reloading") then
		setMunition(player, equippedGun, not munitionNumber, munitionNumber)
	end
end)

-- LIMPA CACHE
Players.PlayerRemoving:Connect(function(player: Player)
	params[player] = nil
	debounce[player] = nil
end)

return {}
