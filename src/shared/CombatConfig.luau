local CombatConfig = {}

-- Downslam / ground slam
CombatConfig.DOWNSLAM_HITBOX_SIZE = Vector3.new(14, 10, 14)
CombatConfig.DOWNSLAM_MAX_REPORT_DISTANCE = 28
CombatConfig.DOWNSLAM_RAGDOLL_DURATION = 2
CombatConfig.DOWNSLAM_KNOCKBACK_POWER = 88
CombatConfig.DOWNSLAM_KNOCKBACK_UP = 42
CombatConfig.DOWNSLAM_CRATER_RADIUS = 14
CombatConfig.DOWNSLAM_CRATER_DAMAGE_RADIUS = 20
CombatConfig.DOWNSLAM_CRATER_DURATION = 8

-- Stun
CombatConfig.NORMAL_STUN_DURATION = 0.1
CombatConfig.NORMAL_STUN_WALKSPEED = 2
CombatConfig.LONG_STUN_DURATION = 2.5
CombatConfig.LONG_STUN_ANIM_ID = "rbxassetid://96757345478020"

-- Ragdoll (R6 spring constraints)
CombatConfig.RAGDOLL_DURATION_DEFAULT = 1
CombatConfig.RAGDOLL_SPRINGS = {
	ArmMax = 1.15,
	ArmMin = 0.55,
	LegMax = 1.35,
	LegMin = 0.65,
	HeadMax = 1.1,
	HeadMin = 0.5,
	Stiffness = 1000,
	Damping = 1,
	MaxForce = 5000,
}

-- VFX
CombatConfig.SLAM_VFX_LIFETIME = 6

-- Basic M1 combo
CombatConfig.M1_COMBO_RESET_TIME = 1.25
CombatConfig.M1_ATTACK_COOLDOWN = 0.38
CombatConfig.M1_HIT_DELAY = 0.14
CombatConfig.M1_DAMAGE_LIGHT = 5
CombatConfig.M1_DAMAGE_FINISHER = 20
CombatConfig.M1_FINISHER_COOLDOWN = 15
CombatConfig.M1_FINISHER_COOLDOWN_TICK = 0.1
CombatConfig.M1_ATTACK_WALKSPEED = 10
CombatConfig.TEMP_STUN_DURATION = 0.2
CombatConfig.TEMP_STUN_WALKSPEED = 2
CombatConfig.EVADE_COOLDOWN = 10
CombatConfig.EVADE_COOLDOWN_TICK = 0.1
CombatConfig.M1_HIT_REACT_ANIM_IDS = {
	"rbxassetid://73266735052470",
	"rbxassetid://129761394733698",
}
CombatConfig.M1_COMBO = {
	{
		AnimId = "rbxassetid://126377714982696",
		LimbName = "Right Arm",
		HitboxSize = Vector3.new(5.5, 5, 6),
		HitboxOffset = Vector3.new(0.8, 0, -3.2),
	},
	{
		AnimId = "rbxassetid://102735836200116",
		LimbName = "Left Arm",
		HitboxSize = Vector3.new(5.5, 5, 6),
		HitboxOffset = Vector3.new(-0.8, 0, -3.2),
	},
	{
		AnimId = "rbxassetid://107313997602190",
		LimbName = "Right Leg",
		HitboxSize = Vector3.new(6, 5.5, 7),
		HitboxOffset = Vector3.new(0.4, -0.5, -3.5),
	},
}

-- Grabbable parts
CombatConfig.GRABBABLE_TAG = "Grabbable"
CombatConfig.GRABBABLE_PICKUP_RANGE = 10
CombatConfig.GRABBABLE_DAMAGE = 20
CombatConfig.GRABBABLE_LIFETIME = 1
CombatConfig.GRABBABLE_SWING_COOLDOWN = 0.55
CombatConfig.GRABBABLE_HITBOX_SIZE = Vector3.new(6, 6, 7)
CombatConfig.GRABBABLE_ANIM_ID = "rbxassetid://126377714982696"
CombatConfig.GRABBABLE_RAGDOLL_DURATION = 2

return CombatConfig
