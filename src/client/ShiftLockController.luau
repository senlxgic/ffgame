--[[
	Custom shift lock with smooth CameraOffset + rotation blend (Spring).
	Toggle: LeftControl (Roblox default). Sinks input so default shift lock never runs.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared:WaitForChild("Spring"))

local ACTION_NAME = "FFAGame_CustomShiftLock"
local TOGGLE_KEY = Enum.KeyCode.LeftControl

local CAMERA_OFFSET = Vector3.new(2.25, 0.85, 0)
local ROTATION_BLEND_THRESHOLD = 0.82
local MOUSE_LOCK_BLEND_THRESHOLD = 0.55

local ShiftLockController = {}
ShiftLockController.__index = ShiftLockController

function ShiftLockController.new(player)
	local self = setmetatable({}, ShiftLockController)

	self._player = player
	self._character = nil
	self._humanoid = nil
	self._hrp = nil
	self._enabled = false
	self._blend = 0
	self._destroyed = false
	self._connections = {}

	local starterPlayer = game:GetService("StarterPlayer")
	starterPlayer.EnableMouseLockOption = false

	self:_bindToggle()
	self:_bindCharacter(player.Character)
	self._connections[#self._connections + 1] = player.CharacterAdded:Connect(function(character)
		self:_bindCharacter(character)
	end)
	self._connections[#self._connections + 1] = player.CharacterRemoving:Connect(function()
		self:_unbindCharacter()
	end)

	self._connections[#self._connections + 1] = RunService.RenderStepped:Connect(function(dt)
		self:_update(dt)
	end)

	return self
end

function ShiftLockController:_bindToggle()
	ContextActionService:BindActionAtPriority(
		ACTION_NAME,
		function(_name, state)
			if state == Enum.UserInputState.Begin and not self._destroyed then
				self:Toggle()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		2000,
		TOGGLE_KEY
	)
end

function ShiftLockController:_bindCharacter(character)
	self:_unbindCharacter()
	if not character then
		return
	end

	self._character = character
	self._humanoid = character:WaitForChild("Humanoid") :: Humanoid
	self._hrp = character:WaitForChild("HumanoidRootPart") :: BasePart

	if self._enabled then
		Spring.target(self._humanoid, 0.8, 7, { CameraOffset = CAMERA_OFFSET })
	else
		Spring.target(self._humanoid, 0.8, 7, { CameraOffset = Vector3.zero })
	end
end

function ShiftLockController:_unbindCharacter()
	if self._humanoid then
		Spring.stop(self._humanoid, "CameraOffset")
		self._humanoid.CameraOffset = Vector3.zero
	end
	self._character = nil
	self._humanoid = nil
	self._hrp = nil
	if not self._enabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

function ShiftLockController:IsEnabled(): boolean
	return self._enabled
end

function ShiftLockController:Toggle()
	self:SetEnabled(not self._enabled)
end

function ShiftLockController:SetEnabled(enabled: boolean)
	if self._enabled == enabled or self._destroyed then
		return
	end

	self._enabled = enabled

	if self._humanoid then
		local targetOffset = if enabled then CAMERA_OFFSET else Vector3.zero
		Spring.target(self._humanoid, 0.78, 7.5, { CameraOffset = targetOffset })
	end

	if not enabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		self._blend = 0
	end
end

function ShiftLockController:_update(dt: number)
	if self._destroyed then
		return
	end

	local humanoid = self._humanoid
	local hrp = self._hrp
	local cam = workspace.CurrentCamera
	if not humanoid or not hrp or not cam then
		return
	end

	local targetBlend = if self._enabled then 1 else 0
	local blendSpeed = if self._enabled then 14 else 11
	self._blend += (targetBlend - self._blend) * math.clamp(dt * blendSpeed, 0, 1)

	if self._enabled and self._blend >= MOUSE_LOCK_BLEND_THRESHOLD then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	elseif not self._enabled and self._blend <= 0.05 then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end

	if self._blend >= ROTATION_BLEND_THRESHOLD then
		local _, yaw = cam.CFrame:ToEulerAnglesYXZ()
		hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, yaw, 0)
		humanoid.AutoRotate = false
	elseif self._blend <= 0.08 and not self._enabled then
		humanoid.AutoRotate = true
	end
end

function ShiftLockController:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true

	ContextActionService:UnbindAction(ACTION_NAME)
	self:_unbindCharacter()

	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)

	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

return ShiftLockController
