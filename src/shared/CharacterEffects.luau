--[[
	Server-authoritative character combat effects (ragdoll, knockback, stun).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local RagdollR6 = require(Shared:WaitForChild("RagdollR6"))

local CharacterEffects = {}

local ragdollTokens: { [Model]: any } = {}
local tempStunTokens: { [Model]: any } = {}

local function getCombatEffectRemote(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return remotes and remotes:FindFirstChild("CombatEffect") :: RemoteEvent?
end

local function fireVisual(targetCharacter: Model, effectName: string, duration: number?)
	local remote = getCombatEffectRemote()
	if not remote then
		return
	end
	local targetPlayer = Players:GetPlayerFromCharacter(targetCharacter)
	remote:FireAllClients(targetPlayer, targetCharacter, effectName, duration or 0)
end

local function setMovementLock(character: Model, duration: number)
	local untilTime = workspace:GetServerTimeNow() + duration
	local existing = character:GetAttribute("MovementLockUntil")
	if typeof(existing) == "number" and existing > untilTime then
		untilTime = existing
	end
	character:SetAttribute("MovementLockUntil", untilTime)
end

function CharacterEffects.IsMovementLocked(character: Model): boolean
	if character:GetAttribute("RagdollActive") == true then
		return true
	end
	local untilTime = character:GetAttribute("MovementLockUntil")
	return typeof(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime
end

function CharacterEffects.Knockback(character: Model, direction: Vector3, power: number, upwardBoost: number?)
	RagdollR6.ApplyImpulse(character, direction, power, upwardBoost)
end

function CharacterEffects.ApplyDamage(character: Model, amount: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid:TakeDamage(amount)
	end
end

function CharacterEffects.ApplyTempStun(character: Model)
	local duration = CombatConfig.TEMP_STUN_DURATION
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	local token = {}
	tempStunTokens[character] = token

	character:SetAttribute("MovementLockUntil", workspace:GetServerTimeNow() + duration)
	character:SetAttribute("TempStunActive", true)
	fireVisual(character, "TempStun", duration)

	humanoid.WalkSpeed = CombatConfig.TEMP_STUN_WALKSPEED

	task.delay(duration, function()
		if tempStunTokens[character] ~= token then
			return
		end
		tempStunTokens[character] = nil
		character:SetAttribute("TempStunActive", false)
	end)
end

function CharacterEffects.ApplyMeleeVictimHit(victim: Model, damage: number)
	CharacterEffects.ApplyDamage(victim, damage)
	fireVisual(victim, "VictimHit", 0)
	CharacterEffects.ApplyTempStun(victim)
end

function CharacterEffects.ApplyVictimHit(
	victim: Model,
	attacker: Model,
	damage: number,
	options: {
		Finisher: boolean?,
		RagdollDuration: number?,
		KnockbackPower: number?,
		KnockbackUp: number?,
	}?
)
	options = options or {}
	CharacterEffects.ApplyDamage(victim, damage)

	local hrp = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local knockDir = if hrp then -hrp.CFrame.LookVector else Vector3.new(0, 0, -1)

	if options.Finisher then
		CharacterEffects.RagdollWithKnockback(
			victim,
			options.RagdollDuration or CombatConfig.DOWNSLAM_RAGDOLL_DURATION,
			knockDir,
			options.KnockbackPower or CombatConfig.DOWNSLAM_KNOCKBACK_POWER,
			options.KnockbackUp or CombatConfig.DOWNSLAM_KNOCKBACK_UP
		)
	else
		fireVisual(victim, "VictimHit", 0)
	end
end

function CharacterEffects.ClearTempStun(character: Model)
	tempStunTokens[character] = nil
	character:SetAttribute("TempStunActive", false)
	character:SetAttribute("MovementLockUntil", workspace:GetServerTimeNow())
end

function CharacterEffects.IsEvadeOnCooldown(character: Model): boolean
	local untilTime = character:GetAttribute("EvadeCooldownUntil")
	return typeof(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime
end

function CharacterEffects.StartEvadeCooldown(character: Model)
	character:SetAttribute("EvadeCooldownUntil", workspace:GetServerTimeNow() + CombatConfig.EVADE_COOLDOWN)
end

function CharacterEffects.ApplyNormalStun(character: Model, duration: number?)
	duration = duration or CombatConfig.NORMAL_STUN_DURATION

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	setMovementLock(character, duration)
	fireVisual(character, "NormalStun", duration)

	local originalSpeed = humanoid.WalkSpeed
	humanoid.WalkSpeed = CombatConfig.NORMAL_STUN_WALKSPEED

	task.delay(duration + 0.02, function()
		if not humanoid.Parent then
			return
		end
		if workspace:GetServerTimeNow() >= (character:GetAttribute("MovementLockUntil") or 0) then
			if humanoid.WalkSpeed <= CombatConfig.NORMAL_STUN_WALKSPEED + 0.01 then
				humanoid.WalkSpeed = originalSpeed
			end
		end
	end)
end

function CharacterEffects.ApplyLongStun(character: Model, duration: number?)
	duration = duration or CombatConfig.LONG_STUN_DURATION

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	setMovementLock(character, duration)
	fireVisual(character, "LongStun", duration)

	local originalSpeed = humanoid.WalkSpeed
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false

	task.delay(duration, function()
		if not humanoid.Parent then
			return
		end
		if not CharacterEffects.IsMovementLocked(character) then
			humanoid.WalkSpeed = originalSpeed
			humanoid.AutoRotate = true
		end
	end)
end

function CharacterEffects.EndRagdoll(character: Model)
	local token = ragdollTokens[character]
	if not token then
		return
	end

	ragdollTokens[character] = nil
	character:SetAttribute("RagdollActive", false)
	RagdollR6.Disable(character)
end

function CharacterEffects.Ragdoll(character: Model, duration: number?)
	duration = duration or CombatConfig.RAGDOLL_DURATION_DEFAULT
	CharacterEffects.RagdollWithKnockback(character, duration, Vector3.new(0, 0, -1), 0, 0)
end

-- Ragdoll first, then impulse so knockback always applies on the physics body.
function CharacterEffects.RagdollWithKnockback(
	character: Model,
	duration: number,
	direction: Vector3,
	power: number,
	upwardBoost: number?
)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	if ragdollTokens[character] then
		CharacterEffects.EndRagdoll(character)
	end

	local token = {}
	ragdollTokens[character] = token

	character:SetAttribute("RagdollActive", true)
	setMovementLock(character, duration)
	fireVisual(character, "Ragdoll", duration)

	local enabled = RagdollR6.Enable(character)
	if enabled and power > 0 then
		task.defer(function()
			if ragdollTokens[character] == token then
				RagdollR6.ApplyImpulse(character, direction, power, upwardBoost)
			end
		end)
	end

	task.delay(duration, function()
		if ragdollTokens[character] == token then
			CharacterEffects.EndRagdoll(character)
		end
	end)
end

function CharacterEffects.IsOnM1Cooldown(character: Model): boolean
	local untilTime = character:GetAttribute("M1CooldownUntil")
	return typeof(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime
end

function CharacterEffects.StartM1Cooldown(character: Model)
	character:SetAttribute("M1CooldownUntil", workspace:GetServerTimeNow() + CombatConfig.M1_FINISHER_COOLDOWN)
end

function CharacterEffects.CleanupCharacter(character: Model)
	CharacterEffects.EndRagdoll(character)
	tempStunTokens[character] = nil
	character:SetAttribute("TempStunActive", false)
end

return CharacterEffects
