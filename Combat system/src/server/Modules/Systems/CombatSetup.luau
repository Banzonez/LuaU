--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local StateHandler = require(script.Parent.CombatStateHandler)
local basicStyle = require(script.Parent.Parent.Utils.CombatStyles.BasicStyle)

local combatStyles = script.Parent.Parent.Utils.CombatStyles

type combatStyle = {
	Player: Player?,
	Settings: Types.StyleSettings,
	StyleName: string,
	Abilities: { [string]: Types.Ability },
}

type combatObject = {
	character: Model,
	Style: combatStyle,
	Settings: Types.StyleSettings,
	State: Types.PlayerCombatState,
	SetStyle: (
		self: combatObject,
		player: Player,
		styleName: string,
		settings: Types.StyleSettingsOverrides?
	) -> boolean,
}

local combatObjects: { [Model]: combatObject } = {}
local initialized = false
local setup = {}

local function mergeCooldowns(
	defaults: Types.AbilityCooldowns,
	overrides: Types.AbilityCooldowns?
): Types.AbilityCooldowns
	local cooldowns = table.clone(defaults)

	if overrides then
		for key, value in pairs(overrides) do
			cooldowns[key] = value
		end
	end

	return cooldowns
end

local function mergeAttack(
	defaults: Types.AttackSettings,
	override: Types.AttackSettingsOverrides
): Types.AttackSettings
	return {
		waitForLanding = if override.waitForLanding == nil then defaults.waitForLanding else override.waitForLanding,
		hitboxSize = override.hitboxSize or defaults.hitboxSize,
		useHitMarker = if override.useHitMarker == nil then defaults.useHitMarker else override.useHitMarker,
		hitboxOffset = override.hitboxOffset or defaults.hitboxOffset,
		activeDuration = override.activeDuration or defaults.activeDuration,
		maxTargets = override.maxTargets or defaults.maxTargets,
		damage = override.damage or defaults.damage,
		stunTime = override.stunTime or defaults.stunTime,
		maxAngle = override.maxAngle or defaults.maxAngle,
		hitDelay = override.hitDelay or defaults.hitDelay,
		recovery = override.recovery or defaults.recovery,
		knockback = override.knockback or defaults.knockback,
		guardDamage = override.guardDamage or defaults.guardDamage,
		guardBreak = if override.guardBreak == nil then defaults.guardBreak else override.guardBreak,
		animation = override.animation or defaults.animation,
	}
end

local function getSettings(settings: Types.StyleSettingsOverrides?): Types.StyleSettings
	local defaults = basicStyle.getSettings()

	if not settings then
		return defaults
	end

	local attacks: { [string]: Types.AttackSettings } = {}

	local lastClick = "Click" .. (settings.ClicksToFinishCombo or defaults.ClicksToFinishCombo)

	for name, attack in pairs(defaults.Attacks) do
		local move = table.clone(attack)

		if string.match(name, "^Click%d+$") then
			move.damage = settings.ClickDamage or move.damage
			move.stunTime = settings.ClickStunTime or move.stunTime
		end

		if name == lastClick and settings.LastClickStunTime then
			move.stunTime = settings.LastClickStunTime
		end

		move.maxAngle = settings.MAX_ANGLE_DEGREES or move.maxAngle
		attacks[name] = move
	end

	-- A setting for a specific move takes priority over the combo defaults.
	if settings.Attacks then
		for name, attack in pairs(settings.Attacks) do
			attacks[name] = mergeAttack(attacks[name] or defaults.Attacks.Click1, attack)
		end
	end

	local ult = settings.UltSettings or defaults.UltSettings

	return {
		AbilityCooldowns = mergeCooldowns(defaults.AbilityCooldowns, settings.AbilityCooldowns),
		ClickComboCooldown = settings.ClickComboCooldown or defaults.ClickComboCooldown,
		ClickCooldown = settings.ClickCooldown or defaults.ClickCooldown,
		ComboResetTime = settings.ComboResetTime or defaults.ComboResetTime,
		ClicksToFinishCombo = settings.ClicksToFinishCombo or defaults.ClicksToFinishCombo,
		Attacks = attacks,
		MAX_ANGLE_DEGREES = settings.MAX_ANGLE_DEGREES or defaults.MAX_ANGLE_DEGREES,
		ClickDamage = settings.ClickDamage or defaults.ClickDamage,
		ClickStunTime = settings.ClickStunTime or defaults.ClickStunTime,
		LastClickStunTime = settings.LastClickStunTime or defaults.LastClickStunTime,
		attackWalkSpeed = settings.attackWalkSpeed or defaults.attackWalkSpeed,
		blockWalkSpeed = settings.blockWalkSpeed or defaults.blockWalkSpeed,
		blockAngle = settings.blockAngle or defaults.blockAngle,
		guardBreakStun = settings.guardBreakStun or defaults.guardBreakStun,
		dashSpeed = settings.dashSpeed or defaults.dashSpeed,
		dashDuration = settings.dashDuration or defaults.dashDuration,
		dashCooldown = settings.dashCooldown or defaults.dashCooldown,
		variantCooldown = settings.variantCooldown or defaults.variantCooldown,
		ultDuration = settings.ultDuration or defaults.ultDuration,
		ultActivationTime = settings.ultActivationTime or defaults.ultActivationTime,
		ultRequired = settings.ultRequired or defaults.ultRequired,
		ultDamageMultiplier = settings.ultDamageMultiplier or defaults.ultDamageMultiplier,
		ultCooldownMultiplier = settings.ultCooldownMultiplier or defaults.ultCooldownMultiplier,
		UltSettings = {
			AbilityCooldowns = mergeCooldowns(defaults.UltSettings.AbilityCooldowns, ult.AbilityCooldowns),
			ClickComboCooldown = ult.ClickComboCooldown or defaults.UltSettings.ClickComboCooldown,
			ClickCooldown = ult.ClickCooldown or defaults.UltSettings.ClickCooldown,
		},
	}
end

local function validateNumber(value: number, minimum: number, maximum: number, field: string)
	assert(value >= minimum and value <= maximum, "Invalid combat setting: " .. field)
end

local function validateAttack(attack: Types.AttackSettings, name: string)
	assert(
		not (attack.waitForLanding and attack.useHitMarker),
		name .. " cannot use both waitForLanding and useHitMarker"
	)

	validateNumber(attack.guardDamage or 1, 0, 10000, name .. ".guardDamage")
	validateNumber(attack.damage, 0, 10000, name .. ".damage")
	validateNumber(attack.maxTargets, 1, 100, name .. ".maxTargets")
	assert(attack.maxTargets % 1 == 0, "maxTargets must be an integer")
	validateNumber(attack.hitDelay, 0, 10, name .. ".hitDelay")
	validateNumber(attack.activeDuration, 0.01, 10, name .. ".activeDuration")
	validateNumber(attack.recovery, attack.hitDelay + attack.activeDuration, 20, name .. ".recovery")
	validateNumber(attack.stunTime, 0, 20, name .. ".stunTime")
	validateNumber(attack.maxAngle, 0, 180, name .. ".maxAngle")

	for _, component in ipairs({ attack.hitboxSize.X, attack.hitboxSize.Y, attack.hitboxSize.Z }) do
		validateNumber(component, 0.1, 100, name .. ".hitboxSize")
	end

	for _, component in ipairs({ attack.knockback.X, attack.knockback.Y, attack.knockback.Z }) do
		validateNumber(component, -500, 500, name .. ".knockback")
	end

	for _, component in ipairs({ attack.hitboxOffset:GetComponents() }) do
		validateNumber(component, -100, 100, name .. ".hitboxOffset")
	end
end

local function createStyle(player: Player?, styleName: string, settings: Types.StyleSettingsOverrides?): combatStyle?
	local styleModule = combatStyles:FindFirstChild(styleName)

	if not styleModule or not styleModule:IsA("ModuleScript") then
		return nil
	end

	local styleFactory = require(styleModule) :: {
		new: (
			Player?,
			Types.StyleSettingsOverrides?
		) -> {
			Player: Player?,
			StyleName: string,
			Settings: Types.StyleSettingsOverrides?,
			Abilities: { [string]: Types.Ability }?,
		},
	}
	local style = styleFactory.new(player, settings)
	local overrides = style.Settings or settings
	local styleSettings = getSettings(overrides)
	local abilities: { [string]: Types.Ability } = style.Abilities or {}

	validateNumber(styleSettings.ClicksToFinishCombo, 1, 20, "ClicksToFinishCombo")
	assert(styleSettings.ClicksToFinishCombo % 1 == 0, "Combo length must be an integer")

	for _, field in ipairs({
		"ClickCooldown",
		"ClickComboCooldown",
		"ComboResetTime",
		"attackWalkSpeed",
		"blockWalkSpeed",
		"guardBreakStun",
		"dashSpeed",
		"dashCooldown",
		"variantCooldown",
		"ultDamageMultiplier",
		"ultCooldownMultiplier",
	}) do
		validateNumber((styleSettings :: any)[field], 0, 500, field)
	end

	validateNumber(styleSettings.ultRequired, 1, 10000, "ultRequired")
	validateNumber(styleSettings.dashDuration, 0.01, 5, "dashDuration")
	validateNumber(styleSettings.ultDuration, 0.01, 500, "ultDuration")
	validateNumber(styleSettings.ultActivationTime, 0.01, 20, "ultActivationTime")
	validateNumber(styleSettings.blockAngle, 0, 180, "blockAngle")
	validateNumber(styleSettings.UltSettings.ClickCooldown, 0, 500, "UltSettings.ClickCooldown")
	validateNumber(styleSettings.UltSettings.ClickComboCooldown, 0, 500, "UltSettings.ClickComboCooldown")

	for name, attack in pairs(styleSettings.Attacks) do
		validateAttack(attack, name)
	end

	for index = 1, styleSettings.ClicksToFinishCombo do
		assert(styleSettings.Attacks["Click" .. index], "Missing combo attack")
	end

	for key, ability in pairs(abilities) do
		local abilitySettings = ability.settings

		validateAttack(abilitySettings.attack, "Ability" .. key)
		validateNumber(abilitySettings.cooldown, 0, 500, "ability cooldown")
		validateNumber(abilitySettings.duration, abilitySettings.attack.recovery, 20, "ability duration")
		validateNumber(abilitySettings.dashSpeed, 0, 200, "ability dash speed")
		validateNumber(abilitySettings.dashDuration, 0, abilitySettings.duration, "ability dash duration")
		validateNumber(abilitySettings.launchSpeed, 0, 200, "ability launch speed")

		local cooldowns = overrides and overrides.AbilityCooldowns
		styleSettings.AbilityCooldowns[key] = (cooldowns and cooldowns[key]) or abilitySettings.cooldown
	end

	for _, cooldown in pairs(styleSettings.AbilityCooldowns) do
		validateNumber(cooldown, 0, 500, "AbilityCooldowns")
	end

	for _, cooldown in pairs(styleSettings.UltSettings.AbilityCooldowns) do
		validateNumber(cooldown, 0, 500, "UltSettings.AbilityCooldowns")
	end

	return { Player = style.Player, StyleName = style.StyleName, Settings = styleSettings, Abilities = abilities }
end

function setup.SetStyle(
	self: combatObject,
	player: Player,
	styleName: string,
	settings: Types.StyleSettingsOverrides?
): boolean
	if player.Character ~= self.character or setup.getCharacterObj(self.character) ~= self then
		return false
	end

	if self.State.State ~= "Idle" or self.State.ultExpiresAt > workspace:GetServerTimeNow() then
		return false
	end

	local style = createStyle(player, styleName, settings)

	if not style then
		return false
	end

	self.Style = style
	self.Settings = style.Settings
	table.clear(self.State.AbilitiesCooldowns)
	self.State.ClickCombo = 0
	self.State.ComboExpiresAt = 0
	self.State.ultCharge = 0

	self.character:SetAttribute("CombatStyle", style.StyleName)
	self.character:SetAttribute("UltCharge", 0)

	return true
end

function setup.createCharacterObj(
	character: Model,
	styleName: string?,
	settings: Types.StyleSettingsOverrides?
): combatObject
	local player = Players:GetPlayerFromCharacter(character)
	local style = createStyle(player, styleName or "BasicStyle", settings)
	assert(style, "Combat style module was not found.")

	local combat: combatObject = {
		character = character,
		Style = style,
		Settings = style.Settings,
		State = StateHandler.getCharacterState(character),
		SetStyle = setup.SetStyle,
	}

	combatObjects[character] = combat
	character:SetAttribute("CombatStyle", style.StyleName)

	return combat
end

function setup.getCharacterObj(character: Model): combatObject?
	local object = combatObjects[character]

	return if object and object.State == StateHandler.peekCharacterState(character) then object else nil
end

function setup:CreateObj(player: Player, settings: Types.StyleSettingsOverrides?): combatObject
	local character = player.Character
	assert(character, "Player has no character.")

	return setup.createCharacterObj(character, nil, settings)
end

function setup:GetPlayerObj(player: Player): combatObject?
	return if player.Character then setup.getCharacterObj(player.Character) else nil
end

function setup.init()
	if initialized then
		return
	end

	initialized = true

	StateHandler.changed.Event:Connect(function(character: Model, state: string, actionId: number?)
		local object = combatObjects[character]

		if state == "Removed" and object and actionId and object.State.actionId <= actionId then
			combatObjects[character] = nil
		end
	end)
end

return setup
