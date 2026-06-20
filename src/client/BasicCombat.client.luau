--[[
	Default M1 punch combo (3 hits). Disabled while holding a grabbable part.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local WeaponData = require(Shared:WaitForChild("WeaponData"))
local LimbHighlight = require(Shared:WaitForChild("LimbHighlight"))
local ItemDisplay = require(Shared:WaitForChild("ItemDisplay"))
local StatusController = require(Shared:WaitForChild("StatusController"))

local Assets = ReplicatedStorage:WaitForChild("Assets")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local MeleeSwing = Remotes:WaitForChild("MeleeSwing") :: RemoteEvent
local MeleeHitResult = Remotes:WaitForChild("MeleeHitResult") :: RemoteEvent

local player = Players.LocalPlayer
local rng = Random.new()

local SWING_SOUNDS = { "Swing1", "Swing2", "Swing3" }
local LIGHT_HIT_SOUNDS = { "Hit1", "Hit2" }

local activeController = nil

local BasicCombat = {}
BasicCombat.__index = BasicCombat

function BasicCombat.new(character: Model, itemHolder: Frame, statusFrame: Frame)
	local self = setmetatable({}, BasicCombat)

	self._character = character
	self._humanoid = character:WaitForChild("Humanoid") :: Humanoid
	self._animator = self._humanoid:WaitForChild("Animator") :: Animator
	self._itemHolder = itemHolder
	self._statusFrame = statusFrame
	self._comboIndex = 0
	self._attacking = false
	self._lastComboTime = 0
	self._savedWalkSpeed = MovementConfig.WALK_SPEED_IDLE
	self._tracks = {}
	self._connections = {}
	self._destroyed = false

	for i, data in CombatConfig.M1_COMBO do
		local anim = Instance.new("Animation")
		anim.AnimationId = data.AnimId
		local track = self._animator:LoadAnimation(anim)
		track.Priority = Enum.AnimationPriority.Action3
		track.Looped = false
		self._tracks[i] = track
	end

	local fists = WeaponData.Get(WeaponData.GetDefaultMeleeId())
	if fists then
		ItemDisplay.ShowWeapon(itemHolder, fists.Name, fists.ImageId)
	end

	self:_bindInput()
	return self
end

function BasicCombat:_addConnection(conn: RBXScriptConnection)
	table.insert(self._connections, conn)
end

function BasicCombat:_isOnM1Cooldown(): boolean
	local untilTime = self._character:GetAttribute("M1CooldownUntil")
	return typeof(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime
end

function BasicCombat:_isLocked(): boolean
	if self._destroyed then
		return true
	end
	if self._character:GetAttribute("HasGrabbable") == true then
		return true
	end
	if self._character:GetAttribute("RagdollActive") == true then
		return true
	end
	if self:_isOnM1Cooldown() then
		return true
	end
	local lockUntil = self._character:GetAttribute("MovementLockUntil")
	if typeof(lockUntil) == "number" and workspace:GetServerTimeNow() < lockUntil then
		return true
	end
	return false
end

function BasicCombat:_playTorsoSFX(folderName: string, soundName: string)
	local torso = self._character:FindFirstChild("Torso")
		or self._character:FindFirstChild("HumanoidRootPart")
	if not torso then
		return
	end
	local folder = Assets:FindFirstChild("SFX")
	local sub = folder and folder:FindFirstChild(folderName)
	local template = sub and sub:FindFirstChild(soundName)
	if template and template:IsA("Sound") then
		local s = template:Clone()
		s.Parent = torso
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
	end
end

function BasicCombat:_playSwingSound()
	local name = SWING_SOUNDS[rng:NextInteger(1, #SWING_SOUNDS)]
	self:_playTorsoSFX("BasicCombatSounds", name)
end

function BasicCombat:_playLightHitSound()
	local name = LIGHT_HIT_SOUNDS[rng:NextInteger(1, #LIGHT_HIT_SOUNDS)]
	self:_playTorsoSFX("BasicCombatSounds", name)
end

function BasicCombat:_playFinisherHitSound()
	self:_playTorsoSFX("BasicCombatSounds", "Hit3")
end

function BasicCombat:_getLimb(limbName: string): BasePart?
	return self._character:FindFirstChild(limbName) :: BasePart?
end

function BasicCombat:_stopConflictingTracks(activeTrack: AnimationTrack?)
	for _, track in self._animator:GetPlayingAnimationTracks() do
		if track ~= activeTrack then
			local priority = track.Priority
			if priority == Enum.AnimationPriority.Movement or priority == Enum.AnimationPriority.Idle then
				track:Stop(0.12)
			end
		end
	end
end

function BasicCombat:_beginAttackWalkSpeed()
	self._savedWalkSpeed = self._humanoid.WalkSpeed
	self._character:SetAttribute("M1Attacking", true)
	self._humanoid.WalkSpeed = CombatConfig.M1_ATTACK_WALKSPEED
end

function BasicCombat:_endAttackWalkSpeed()
	self._character:SetAttribute("M1Attacking", false)
	if not self:_isLocked() and self._character:GetAttribute("TempStunActive") ~= true then
		self._humanoid.WalkSpeed = self._savedWalkSpeed
	end
end

function BasicCombat:_waitForTrackEnd(track: AnimationTrack)
	local length = track.Length
	if length <= 0 then
		length = 0.45
	end

	local finished = false
	local conn = track.Stopped:Connect(function()
		finished = true
	end)

	local elapsed = 0
	while not finished and elapsed < length + 0.15 and not self._destroyed do
		elapsed += task.wait()
	end

	if conn.Connected then
		conn:Disconnect()
	end

	self:_endAttackWalkSpeed()
	self._attacking = false
end

function BasicCombat:_startM1CooldownStatus()
	StatusController.Show(self._statusFrame, "M1: ", CombatConfig.M1_FINISHER_COOLDOWN, {
		tickStep = CombatConfig.M1_FINISHER_COOLDOWN_TICK,
		countdownFrom = CombatConfig.M1_FINISHER_COOLDOWN,
	})
end

function BasicCombat:_performAttack()
	if self._attacking or self:_isLocked() then
		return
	end

	local now = os.clock()
	if now - self._lastComboTime > CombatConfig.M1_COMBO_RESET_TIME then
		self._comboIndex = 0
	end
	if now - self._lastComboTime < CombatConfig.M1_ATTACK_COOLDOWN then
		return
	end

	self._comboIndex = (self._comboIndex % 3) + 1
	self._lastComboTime = now
	self._attacking = true

	local comboIndex = self._comboIndex
	local data = CombatConfig.M1_COMBO[comboIndex]
	local track = self._tracks[comboIndex]

	if comboIndex == 3 then
		self:_startM1CooldownStatus()
	end

	self:_beginAttackWalkSpeed()
	self:_stopConflictingTracks(track)

	LimbHighlight.Flash(self:_getLimb(data.LimbName), Color3.fromRGB(255, 255, 255), 0.3)
	self:_playSwingSound()

	if comboIndex == 3 then
		self:_playTorsoSFX("Combat", "Warning")
	end

	if track then
		track:Play(0.08)
		task.spawn(function()
			self:_waitForTrackEnd(track)
		end)
	end

	task.delay(CombatConfig.M1_HIT_DELAY, function()
		if not self._destroyed then
			MeleeSwing:FireServer(comboIndex)
		end
	end)
end

function BasicCombat:_bindInput()
	self:_addConnection(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or self._destroyed then
			return
		end
		local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if isClick and self._character:GetAttribute("HasGrabbable") ~= true then
			self:_performAttack()
		end
	end))

	self:_addConnection(MeleeHitResult.OnClientEvent:Connect(function(comboIndex: number, didHit: boolean, startedCooldown: boolean?)
		if not didHit or typeof(comboIndex) ~= "number" then
			return
		end
		if comboIndex == 3 then
			self:_playFinisherHitSound()
		else
			self:_playLightHitSound()
		end
		if startedCooldown and comboIndex == 3 then
			self._comboIndex = 0
		end
	end))
end

function BasicCombat:Destroy()
	self._destroyed = true
	self._character:SetAttribute("M1Attacking", false)
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
end

local function bindCharacter(character: Model)
	if activeController then
		activeController:Destroy()
	end

	local playerGui = player:WaitForChild("PlayerGui")
	local main = playerGui:WaitForChild("Main") :: ScreenGui
	local canvas = main:WaitForChild("Canvas") :: Frame
	local itemHolder = canvas:WaitForChild("ItemHolder") :: Frame
	local statusFrame = canvas:WaitForChild("StatusFrame") :: Frame

	activeController = BasicCombat.new(character, itemHolder, statusFrame)
end

if player.Character then
	bindCharacter(player.Character)
end
player.CharacterAdded:Connect(bindCharacter)
