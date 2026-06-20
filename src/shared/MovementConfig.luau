-- Shared movement / stamina tuning.
local MovementConfig = {}

-- Stamina
MovementConfig.STAMINA_MAX = 100
MovementConfig.STAMINA_DASH_COST = 20
MovementConfig.STAMINA_DOUBLE_JUMP_COST = 10
MovementConfig.STAMINA_REGEN_DELAY = 1
MovementConfig.STAMINA_REGEN_RATE = 45 -- per second after delay
MovementConfig.STAMINA_BAR_HIDE_DELAY = 1.35
MovementConfig.STAMINA_BAR_REGEN_SHOW_DELAY = 0.85

-- Stamina UI spring tuning (damping, frequency) — lower frequency = slower/smoother
MovementConfig.STAMINA_UI_SHOW_DAMPING = 0.88
MovementConfig.STAMINA_UI_SHOW_FREQ = 4.5
MovementConfig.STAMINA_UI_HIDE_DAMPING = 0.92
MovementConfig.STAMINA_UI_HIDE_FREQ = 3.8
MovementConfig.STAMINA_BAR_SIZE_DAMPING = 0.92
MovementConfig.STAMINA_BAR_SIZE_FREQ = 3.5

-- Dash
MovementConfig.DASH_DEBOUNCE = 0.1
MovementConfig.DASH_DURATION = 0.76
MovementConfig.DASH_SPEED_START = 105
MovementConfig.DASH_SPEED_END = 22
MovementConfig.DASH_WALL_CHECK = 4.5
MovementConfig.DASH_KEY = Enum.KeyCode.Q
MovementConfig.DASH_ANIM_FADE_OUT = 0.32

MovementConfig.DASH_ANIM_IDS = {
	Front = "rbxassetid://76117904327844",
	Back = "rbxassetid://103989343711041",
	Right = "rbxassetid://134160828302842",
	Left = "rbxassetid://134871133898277",
}

-- Double jump
MovementConfig.DOUBLE_JUMP_COOLDOWN = 2
MovementConfig.DOUBLE_JUMP_COOLDOWN_TICK = 0.1
MovementConfig.DOUBLE_JUMP_POWER = 68
MovementConfig.DOUBLE_JUMP_HORIZONTAL_BOOST = 1.18
MovementConfig.DOUBLE_JUMP_MIN_AIR_TIME = 0.18
MovementConfig.DOUBLE_JUMP_ANIM_ID = "rbxassetid://94926886118662"

-- Land / downslam
MovementConfig.LAND_MIN_AIR_TIME = 1
MovementConfig.LAND_ANIM_ID = "rbxassetid://114819585590600"
MovementConfig.DOWNSLAM_ANIM_ID = "rbxassetid://101392128566949"
MovementConfig.DOWNSLAM_WINDOW_START = 0.1
MovementConfig.DOWNSLAM_WINDOW_END = 0.5
MovementConfig.DOWNSLAM_COOLDOWN = 10
MovementConfig.DOWNSLAM_COOLDOWN_TICK = 0.1
MovementConfig.DOWNSLAM_DOWNWARD_SPEED = 95
-- Locomotion: start at 16, smooth ramp to sprint speed while moving
MovementConfig.WALK_SPEED_MIN = 16
MovementConfig.WALK_SPEED_MAX = 26
MovementConfig.WALK_SPEED_RAMP_TIME = 0.45
MovementConfig.WALK_SPEED_IDLE = 16
MovementConfig.WALK_SPEED_STOP_LERP = 12

MovementConfig.WALK_ANIM_ID = "rbxassetid://76468273182072"
MovementConfig.RUN_ANIM_ID = "rbxassetid://88359403231058"
MovementConfig.LOCOMOTION_BLEND_LERP = 9
MovementConfig.LOCOMOTION_ANIM_FADE = 0.28
MovementConfig.LOCOMOTION_STOP_FADE = 0.12
MovementConfig.WALK_ANIM_SPEED_MIN = 0.9
MovementConfig.WALK_ANIM_SPEED_MAX = 1.15
MovementConfig.RUN_ANIM_SPEED_MIN = 0.95
MovementConfig.RUN_ANIM_SPEED_MAX = 1.5
MovementConfig.FOV_MIN = 70
MovementConfig.FOV_MAX = 80
MovementConfig.FOV_LERP_SPEED = 10

return MovementConfig
