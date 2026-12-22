--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local basicStyle = {}

local function getAttackSettings(animation: string): Types.AttackSettings
	return {
		hitboxSize = Vector3.new(4, 5, 5),
		hitboxOffset = CFrame.new(0, 0, -3),
		activeDuration = 0.12,
		maxTargets = 1,
		damage = 5,
		stunTime = 0.45,
		maxAngle = 75,
		hitDelay = 0.18,
		recovery = 0.45,
		knockback = Vector3.zero,
		guardBreak = false,
		guardDamage = 1,
		animation = animation,
	}
end

function basicStyle.getSettings(): Types.StyleSettings
	local attacks: { [string]: Types.AttackSettings } = {}

	for index = 1, 4 do
		attacks["Click" .. index] = getAttackSettings("Click" .. index)
	end

	attacks.Click4.recovery = 0.8
	attacks.Click4.stunTime = 0.8
	attacks.Click4.damage = 8
	attacks.Click4.guardDamage = 2
	attacks.Click4.knockback = Vector3.new(0, 12, -35)

	attacks.Uppercut = getAttackSettings("Uppercut")
	attacks.Uppercut.recovery = 0.85
	attacks.Uppercut.stunTime = 0.85
	attacks.Uppercut.damage = 8
	attacks.Uppercut.guardDamage = 2
	attacks.Uppercut.knockback = Vector3.new(0, 55, -5)

	attacks.Downcut = getAttackSettings("Downcut")
	attacks.Downcut.hitboxSize = Vector3.new(6, 8, 6)
	attacks.Downcut.hitboxOffset = CFrame.new(0, -2, -2)
	attacks.Downcut.recovery = 0.85
	attacks.Downcut.stunTime = 0.9
	attacks.Downcut.damage = 8
	attacks.Downcut.guardDamage = 2
	attacks.Downcut.knockback = Vector3.new(0, -55, -8)

	attacks.DashFront = getAttackSettings("DashFront")
	attacks.DashFront.damage = 4
	attacks.DashFront.hitDelay = 0.12
	attacks.DashFront.recovery = 0.5
	attacks.DashFront.activeDuration = 0.2

	return {
		AbilityCooldowns = { ["1"] = 4, ["2"] = 6, ["3"] = 8, ["4"] = 7 },
		ClickComboCooldown = 0.25,
		ClickCooldown = 0.1,
		ComboResetTime = 1,
		ClicksToFinishCombo = 4,
		Attacks = attacks,
		MAX_ANGLE_DEGREES = 75,
		ClickDamage = 5,
		ClickStunTime = 0.45,
		LastClickStunTime = 0.8,
		attackWalkSpeed = 8,
		blockWalkSpeed = 6,
		blockAngle = 75,
		guardBreakStun = 1.2,
		dashSpeed = 55,
		dashDuration = 0.25,
		dashCooldown = 1.5,
		variantCooldown = 1.5,
		ultDuration = 20,
		ultActivationTime = 0.6,
		ultRequired = 200,
		ultDamageMultiplier = 1.4,
		ultCooldownMultiplier = 0.7,
		UltSettings = {
			AbilityCooldowns = { ["1"] = 2, ["2"] = 4, ["3"] = 5, ["4"] = 5 },
			ClickComboCooldown = 0.15,
			ClickCooldown = 0.05,
		},
	}
end

function basicStyle.new(player: Player?, settings: Types.StyleSettingsOverrides?)
	local abilities: { [string]: Types.Ability } = {}

	local moves = {
		{ name = "Straight Strike", damage = 11, guardDamage = 2, cooldown = 4 },
		{ name = "Knee Rush", damage = 13, guardDamage = 4, cooldown = 6 },
		{ name = "Spinning Kick", damage = 15, guardDamage = 3, cooldown = 8 },
		{ name = "Aerial Slam", damage = 17, guardDamage = 6, cooldown = 7 },
	}

	for index, move in ipairs(moves) do
		local attack = getAttackSettings("Ability" .. index)
		attack.guardDamage = move.guardDamage
		attack.damage = move.damage
		attack.recovery = 0.8
		attack.stunTime = 0.7
		attack.hitDelay = 0.25

		abilities[tostring(index)] = {
			settings = {
				name = move.name,
				targetMode = "singleTarget",
				duration = 0.8,
				cooldown = move.cooldown,
				dashSpeed = 0,
				dashDuration = 0,
				launchSpeed = 0,
				attack = attack,
			},
		}
	end

	local straightStrike = abilities["1"].settings
	straightStrike.attack.hitboxSize = Vector3.new(4, 5, 8)
	straightStrike.attack.hitboxOffset = CFrame.new(0, 0, -4)

	local kneeRush = abilities["2"].settings
	kneeRush.ultGuardBreak = true
	kneeRush.dashSpeed = 40
	kneeRush.dashDuration = 0.3
	kneeRush.attack.activeDuration = 0.25
	kneeRush.attack.knockback = Vector3.new(0, 15, -25)

	local spinningKick = abilities["3"].settings
	spinningKick.ultGuardBreak = true
	spinningKick.targetMode = "area"
	spinningKick.attack.hitboxSize = Vector3.new(10, 5, 10)
	spinningKick.attack.hitboxOffset = CFrame.identity
	spinningKick.attack.maxTargets = 4
	spinningKick.attack.maxAngle = 180

	local aerialSlam = abilities["4"].settings
	aerialSlam.targetMode = "area"
	aerialSlam.duration = 1
	aerialSlam.launchSpeed = 28
	aerialSlam.attack.hitDelay = 0.15
	aerialSlam.attack.waitForLanding = true
	aerialSlam.attack.recovery = 1
	aerialSlam.attack.hitboxSize = Vector3.new(10, 8, 10)
	aerialSlam.attack.hitboxOffset = CFrame.new(0, -2, 0)
	aerialSlam.attack.maxTargets = 4
	aerialSlam.attack.maxAngle = 180
	aerialSlam.ultGuardBreak = true
	aerialSlam.attack.knockback = Vector3.new(0, -25, -10)

	return {
		Player = player,
		Settings = settings or basicStyle.getSettings(),
		StyleName = "BasicStyle",
		Abilities = abilities,
	}
end

return basicStyle
