--[[
	Grabbable part combat tuning and attribute helpers.
]]

local CombatConfig = require(script.Parent:WaitForChild("CombatConfig"))

local GrabbableCombat = {}

function GrabbableCombat.GetDamage(part: BasePart): number
	local attr = part:GetAttribute("Damage")
	if typeof(attr) == "number" then
		return attr
	end
	return CombatConfig.GRABBABLE_DAMAGE
end

function GrabbableCombat.GetKnockbackPower(part: BasePart): number
	local attr = part:GetAttribute("KnockbackPower")
	if typeof(attr) == "number" then
		return attr
	end
	return CombatConfig.DOWNSLAM_KNOCKBACK_POWER
end

function GrabbableCombat.GetKnockbackUp(part: BasePart): number
	local attr = part:GetAttribute("KnockbackUp")
	if typeof(attr) == "number" then
		return attr
	end
	return CombatConfig.DOWNSLAM_KNOCKBACK_UP
end

function GrabbableCombat.GetLifetime(part: BasePart): number
	local attr = part:GetAttribute("Lifetime")
	if typeof(attr) == "number" then
		return attr
	end
	return CombatConfig.GRABBABLE_LIFETIME
end

return GrabbableCombat
