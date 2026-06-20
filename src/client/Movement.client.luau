-- Stamina, directional dash, double jump, downslam, and momentum-based running.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local StaminaController = require(Shared:WaitForChild("StaminaController"))
local StatusController = require(Shared:WaitForChild("StatusController"))
local HighlightHelper = require(Shared:WaitForChild("HighlightHelper"))
local CombatHitbox = require(Shared:WaitForChild("CombatHitbox"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Assets = ReplicatedStorage:WaitForChild("Assets")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DownslamImpact = Remotes:WaitForChild("DownslamImpact") :: RemoteEvent
local EvadeActivate = Remotes:WaitForChild("EvadeActivate") :: RemoteEvent
local EvadeConfirmed = Remotes:WaitForChild("EvadeConfirmed") :: RemoteEvent

local EVADE_GOLD = Color3.fromRGB(255, 200, 70)

type DashDirection = "Front" | "Back" | "Left" | "Right"

local function loadAnimation(animator: Animator, assetId: string, priority: Enum.AnimationPriority?): AnimationTrack
	local animation = Instance.new("Animation")
	animation.AnimationId = assetId
	local track = animator:LoadAnimation(animation)
	track.Priority = priority or Enum.AnimationPriority.Action
	return track
end

local function loadLocomotionAnimation(animator: Animator, assetId: string): AnimationTrack
	-- Action sits above default Animate walk/run (Movement) so we don't double-play.
	local track = loadAnimation(animator, assetId, Enum.AnimationPriority.Action)
	track.Looped = true
	return track
end

local function smoothstep(alpha: number): number
	alpha = math.clamp(alpha, 0, 1)
	return alpha * alpha * (3 - 2 * alpha)
end

local function playSoundFromFolder(folder: Instance?, soundName: string, parent: Instance?)
	if not folder then
		return
	end
	local template = folder:FindFirstChild(soundName)
	if template and template:IsA("Sound") then
		local sound = template:Clone()
		sound.Parent = parent or workspace
		sound:Play()
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end
end

local function playTorsoMovementSFX(character: Model, soundName: string)
	local torso = character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")
		or character:FindFirstChild("UpperTorso")
	if not torso then
		return
	end
	local sfx = Assets:FindFirstChild("SFX")
	local movement = sfx and sfx:FindFirstChild("Movement")
	playSoundFromFolder(movement, soundName, torso)
end

local function playSound(pathCategory: string, pathName: string, subFolder: string?)
	local folder = Assets:FindFirstChild(pathCategory)
	if subFolder and folder then
		folder = folder:FindFirstChild(subFolder)
	end
	playSoundFromFolder(folder, pathName)
end

local function getDashDirection(hrp: BasePart, humanoid: Humanoid): DashDirection
	local worldMove = humanoid.MoveDirection
	if worldMove.Magnitude < 0.05 then
		worldMove = hrp.CFrame.LookVector
	end

	local localMove = hrp.CFrame:VectorToObjectSpace(worldMove)
	local absX = math.abs(localMove.X)
	local absZ = math.abs(localMove.Z)

	if absZ >= absX then
		return if localMove.Z < 0 then "Front" else "Back"
	end
	return if localMove.X > 0 then "Right" else "Left"
end

local function getWorldDashVector(hrp: BasePart, _humanoid: Humanoid, dir: DashDirection): Vector3
	local localDir = ({
		Front = Vector3.new(0, 0, -1),
		Back = Vector3.new(0, 0, 1),
		Left = Vector3.new(-1, 0, 0),
		Right = Vector3.new(1, 0, 0),
	})[dir]
	return hrp.CFrame:VectorToWorldSpace(localDir).Unit
end

local Movement = {}
Movement.__index = Movement

function Movement.new(character: Model)
	local self = setmetatable({}, Movement)

	self._character = character
	self._humanoid = character:WaitForChild("Humanoid") :: Humanoid
	self._hrp = character:WaitForChild("HumanoidRootPart") :: BasePart
	self._animator = self._humanoid:WaitForChild("Animator") :: Animator

	self._stamina = nil
	self._connections = {}
	self._destroyed = false

	self._walkSpeed = MovementConfig.WALK_SPEED_IDLE
	self._moveTime = 0
	self._runBlend = 0
	self._locomotionActive = false
	self._runTrackPlaying = false
	self._walkTrack = loadLocomotionAnimation(self._animator, MovementConfig.WALK_ANIM_ID)
	self._runTrack = loadLocomotionAnimation(self._animator, MovementConfig.RUN_ANIM_ID)

	self._usedDoubleJump = false
	self._doubleJumpCooldownUntil = 0
	self._suppressJumpSound = false
	self._airborneTime = 0

	self._dashBusy = false
	self._lastDashTime = 0
	self._evadePending = false
	self._dashTracks = {}

	self._doubleJumpTrack = loadAnimation(self._animator, MovementConfig.DOUBLE_JUMP_ANIM_ID)
	self._landTrack = loadAnimation(self._animator, MovementConfig.LAND_ANIM_ID)
	self._downslamTrack = loadAnimation(self._animator, MovementConfig.DOWNSLAM_ANIM_ID)

	for dir, id in MovementConfig.DASH_ANIM_IDS do
		self._dashTracks[dir :: DashDirection] = loadAnimation(self._animator, id)
	end

	self._downslamActive = false
	self._downslamWindowOpenAt = 0
	self._downslamWindowCloseAt = 0
	self._downslamCooldownUntil = 0
	self._wasAirborne = false
	self._peakAirborneTime = 0

	self:_bindUI()
	self:_bindCharacter()
	self:_bindInput()
	self:_bindEvade()
	self:_bindRunLoop()

	return self
end

function Movement:_addConnection(conn: RBXScriptConnection)
	table.insert(self._connections, conn)
end

function Movement:_bindUI()
	local playerGui = player:WaitForChild("PlayerGui")
	local main = playerGui:WaitForChild("Main") :: ScreenGui
	local canvas = main:WaitForChild("Canvas") :: Frame
	local staminaHolder = canvas:WaitForChild("StaminaHolder") :: Frame
	local staminaBar = staminaHolder:WaitForChild("StaminaBar") :: GuiObject
	self._statusFrame = canvas:WaitForChild("StatusFrame") :: Frame

	self._stamina = StaminaController.new(staminaBar :: GuiObject, staminaHolder :: GuiObject)
end

function Movement:_bindCharacter()
	local humanoid = self._humanoid

	self:_addConnection(humanoid.StateChanged:Connect(function(_old, new)
		if new == Enum.HumanoidStateType.Landed then
			if self._downslamActive then
				self:_onDownslamLand()
			elseif self._peakAirborneTime >= MovementConfig.LAND_MIN_AIR_TIME then
				self:_onNormalLand()
			end
			self._peakAirborneTime = 0
			self._usedDoubleJump = false
			self._downslamActive = false
			self._downslamWindowOpenAt = 0
			self._downslamWindowCloseAt = 0
		elseif new == Enum.HumanoidStateType.Jumping and not self._suppressJumpSound then
			playSound("SFX", "Jump", "Movement")
		end
		if new == Enum.HumanoidStateType.Jumping then
			self._suppressJumpSound = false
		end
	end))

end

function Movement:_stopOtherLocomotionTracks()
	local walkId = MovementConfig.WALK_ANIM_ID
	local runId = MovementConfig.RUN_ANIM_ID
	local fade = MovementConfig.LOCOMOTION_ANIM_FADE

	for _, track in self._animator:GetPlayingAnimationTracks() do
		if track == self._walkTrack or track == self._runTrack then
			continue
		end
		local anim = track.Animation
		local animId = anim and anim.AnimationId
		if animId == walkId or animId == runId then
			track:Stop(fade)
		elseif track.Priority == Enum.AnimationPriority.Movement then
			track:Stop(fade)
		end
	end
end

function Movement:_stopLocomotionTracks()
	local fade = MovementConfig.LOCOMOTION_STOP_FADE
	if self._walkTrack and self._walkTrack.IsPlaying then
		self._walkTrack:Stop(fade)
	end
	if self._runTrack and self._runTrack.IsPlaying then
		self._runTrack:Stop(fade)
	end
	self._locomotionActive = false
	self._runTrackPlaying = false
	self._runBlend = 0
end

function Movement:_updateLocomotion(dt: number, moving: boolean, grounded: boolean)
	local walkTrack = self._walkTrack
	local runTrack = self._runTrack
	if not walkTrack or not runTrack then
		return
	end

	local fade = MovementConfig.LOCOMOTION_ANIM_FADE
	local shouldLocomote = moving and grounded and not self._dashBusy

	if not shouldLocomote then
		if self._locomotionActive then
			self:_stopLocomotionTracks()
		else
			self._runBlend = math.max(0, self._runBlend - dt * 12)
		end
		return
	end

	local span = MovementConfig.WALK_SPEED_MAX - MovementConfig.WALK_SPEED_MIN
	local targetRunBlend = 0
	if span > 0 then
		targetRunBlend = smoothstep((self._walkSpeed - MovementConfig.WALK_SPEED_MIN) / span)
	end

	local blendLerp = math.clamp(dt * MovementConfig.LOCOMOTION_BLEND_LERP, 0, 1)
	self._runBlend = self._runBlend + (targetRunBlend - self._runBlend) * blendLerp

	local walkWeight = 1 - self._runBlend
	local runWeight = self._runBlend

	if not self._locomotionActive then
		self._locomotionActive = true
		self:_stopOtherLocomotionTracks()
		walkTrack:Play(fade)
	end

	walkTrack:AdjustWeight(walkWeight, fade)
	walkTrack:AdjustSpeed(
		MovementConfig.WALK_ANIM_SPEED_MIN
			+ (MovementConfig.WALK_ANIM_SPEED_MAX - MovementConfig.WALK_ANIM_SPEED_MIN) * (1 - self._runBlend)
	)

	if runWeight > 0.15 then
		if not self._runTrackPlaying then
			self._runTrackPlaying = true
			runTrack:Play(fade)
		end
		runTrack:AdjustWeight(runWeight, fade)
		runTrack:AdjustSpeed(
			MovementConfig.RUN_ANIM_SPEED_MIN
				+ (MovementConfig.RUN_ANIM_SPEED_MAX - MovementConfig.RUN_ANIM_SPEED_MIN) * self._runBlend
		)
	elseif self._runTrackPlaying then
		self._runTrackPlaying = false
		runTrack:Stop(fade)
	end
end

function Movement:_bindInput()
	self:_addConnection(UserInputService.InputBegan:Connect(function(input, processed)
		if self._destroyed then
			return
		end

		if not processed and input.KeyCode == MovementConfig.DASH_KEY then
			self:_tryDash()
			return
		end

		local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if isClick then
			self:_tryDownslam()
		end
	end))

	self:_addConnection(UserInputService.JumpRequest:Connect(function()
		if self._destroyed then
			return
		end
		self:_tryDoubleJump()
	end))
end

function Movement:_isCombatLocked(): boolean
	if self._character:GetAttribute("RagdollActive") == true then
		return true
	end
	local lockUntil = self._character:GetAttribute("MovementLockUntil")
	if typeof(lockUntil) == "number" and workspace:GetServerTimeNow() < lockUntil then
		return true
	end
	return false
end

function Movement:_isEvadeOnCooldown(): boolean
	local untilTime = self._character:GetAttribute("EvadeCooldownUntil")
	return typeof(untilTime) == "number" and workspace:GetServerTimeNow() < untilTime
end

function Movement:_startEvadeCooldownStatus()
	StatusController.Show(self._statusFrame, "Evade ", CombatConfig.EVADE_COOLDOWN, {
		tickStep = CombatConfig.EVADE_COOLDOWN_TICK,
		countdownFrom = CombatConfig.EVADE_COOLDOWN,
	})
end

function Movement:_bindEvade()
	self:_addConnection(EvadeConfirmed.OnClientEvent:Connect(function()
		if self._destroyed then
			return
		end
		self._evadePending = false
		if not self._stamina or not self._stamina:TrySpend(MovementConfig.STAMINA_DASH_COST) then
			return
		end
		self:_startEvadeCooldownStatus()
		self:_executeDash(true)
	end))
end

function Movement:_walkSpeedFromMoveTime(moveTime: number): number
	local minSpeed = MovementConfig.WALK_SPEED_MIN
	local maxSpeed = MovementConfig.WALK_SPEED_MAX
	local rampTime = MovementConfig.WALK_SPEED_RAMP_TIME

	local alpha = smoothstep(math.clamp(moveTime / rampTime, 0, 1))
	return minSpeed + (maxSpeed - minSpeed) * alpha
end

function Movement:_isGrounded(): boolean
	local humanoid = self._humanoid
	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Landed or state == Enum.HumanoidStateType.Running then
		return true
	end
	if state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.Seated then
		return true
	end
	return humanoid.FloorMaterial ~= Enum.Material.Air
end

function Movement:_openDownslamWindow()
	local now = os.clock()
	self._downslamWindowOpenAt = now + MovementConfig.DOWNSLAM_WINDOW_START
	self._downslamWindowCloseAt = now + MovementConfig.DOWNSLAM_WINDOW_END
end

function Movement:_isInDownslamWindow(): boolean
	local now = os.clock()
	return now >= self._downslamWindowOpenAt and now <= self._downslamWindowCloseAt
end

function Movement:_onNormalLand()
	if self._landTrack then
		self._landTrack:Play(0.05)
	end
	playSound("SFX", "Land", "Movement")
end

function Movement:_getGroundPosition(): Vector3?
	local fromHrp = CombatHitbox.GetGroundPosition(self._hrp.Position, self._character, 80)
	if fromHrp then
		return fromHrp
	end
	local fromFeet = CombatHitbox.GetGroundPosition(
		self._hrp.Position - Vector3.new(0, 2.5, 0),
		self._character,
		80
	)
	return fromFeet
end

function Movement:_onDownslamLand()
	if self._downslamTrack and self._downslamTrack.IsPlaying then
		self._downslamTrack:Stop(0.05)
	end

	playSound("SFX", "downslam", "Combat")

	local landPos = self:_getGroundPosition() or self._hrp.Position
	DownslamImpact:FireServer(landPos)
end

function Movement:_tryDownslam()
	if self:_isCombatLocked() then
		return
	end
	if self._downslamActive then
		return
	end
	if os.clock() < self._downslamCooldownUntil then
		return
	end
	if not self:_isInDownslamWindow() then
		return
	end
	if self:_isGrounded() then
		return
	end

	self._downslamActive = true
	self._downslamWindowOpenAt = 0
	self._downslamWindowCloseAt = 0
	self._downslamCooldownUntil = os.clock() + MovementConfig.DOWNSLAM_COOLDOWN

	HighlightHelper.DamageHighlight(self._character, Color3.fromRGB(255, 40, 40))
	playSound("SFX", "Warning", "Combat")

	self._downslamTrack:Play(0.05)

	local vel = self._hrp.AssemblyLinearVelocity
	self._hrp.AssemblyLinearVelocity = Vector3.new(
		vel.X * 0.35,
		-MovementConfig.DOWNSLAM_DOWNWARD_SPEED,
		vel.Z * 0.35
	)
	self._humanoid:ChangeState(Enum.HumanoidStateType.Freefall)

	StatusController.Show(self._statusFrame, "Downslam: ", MovementConfig.DOWNSLAM_COOLDOWN, {
		tickStep = MovementConfig.DOWNSLAM_COOLDOWN_TICK,
		countdownFrom = MovementConfig.DOWNSLAM_COOLDOWN,
	})
end

function Movement:_bindRunLoop()
	self:_addConnection(RunService.RenderStepped:Connect(function(dt)
		if self._destroyed then
			return
		end

		local humanoid = self._humanoid
		local grounded = self:_isGrounded()

		if grounded then
			self._airborneTime = 0
			self._wasAirborne = false
		else
			self._airborneTime += dt
			self._wasAirborne = true
			if self._airborneTime > self._peakAirborneTime then
				self._peakAirborneTime = self._airborneTime
			end
		end

		if self._downslamActive and not grounded and not self:_isCombatLocked() then
			local vel = self._hrp.AssemblyLinearVelocity
			local downY = math.min(vel.Y, -MovementConfig.DOWNSLAM_DOWNWARD_SPEED)
			self._hrp.AssemblyLinearVelocity = Vector3.new(vel.X * 0.92, downY, vel.Z * 0.92)
		end

		if self._character:GetAttribute("TempStunActive") == true then
			humanoid.WalkSpeed = CombatConfig.TEMP_STUN_WALKSPEED
			if self._locomotionActive then
				self:_stopLocomotionTracks()
				self._locomotionActive = false
			end
			return
		end

		if self._character:GetAttribute("M1Attacking") == true then
			humanoid.WalkSpeed = CombatConfig.M1_ATTACK_WALKSPEED
			if self._locomotionActive then
				self:_stopLocomotionTracks()
				self._locomotionActive = false
			end
			return
		end

		if self:_isCombatLocked() then
			return
		end

		local moving = humanoid.MoveDirection.Magnitude > 0.1

		if moving then
			self._moveTime += dt
			self._walkSpeed = self:_walkSpeedFromMoveTime(self._moveTime)
		else
			self._moveTime = 0
			local idle = MovementConfig.WALK_SPEED_IDLE
			local lerpAlpha = math.clamp(dt * MovementConfig.WALK_SPEED_STOP_LERP, 0, 1)
			self._walkSpeed = self._walkSpeed + (idle - self._walkSpeed) * lerpAlpha
		end

		humanoid.WalkSpeed = self._walkSpeed

		self:_updateLocomotion(dt, moving, grounded)

		local speedAlpha = math.clamp(
			(self._walkSpeed - MovementConfig.WALK_SPEED_MIN)
				/ (MovementConfig.WALK_SPEED_MAX - MovementConfig.WALK_SPEED_MIN),
			0,
			1
		)

		if camera then
			local targetFov = MovementConfig.FOV_MIN
				+ (MovementConfig.FOV_MAX - MovementConfig.FOV_MIN) * speedAlpha
			local alpha = math.clamp(dt * MovementConfig.FOV_LERP_SPEED, 0, 1)
			camera.FieldOfView = camera.FieldOfView + (targetFov - camera.FieldOfView) * alpha
		end
	end))
end

function Movement:_tryEvade()
	if self._dashBusy or self._evadePending then
		return
	end
	if os.clock() - self._lastDashTime < MovementConfig.DASH_DEBOUNCE then
		return
	end
	if self._character:GetAttribute("HasGrabbable") == true then
		return
	end
	if self._character:GetAttribute("TempStunActive") ~= true then
		return
	end
	if self:_isEvadeOnCooldown() then
		return
	end

	self._evadePending = true
	EvadeActivate:FireServer()
	task.delay(0.35, function()
		if self._evadePending and not self._destroyed then
			self._evadePending = false
		end
	end)
end

function Movement:_tryDash()
	if self._dashBusy then
		return
	end
	if os.clock() - self._lastDashTime < MovementConfig.DASH_DEBOUNCE then
		return
	end

	if self._character:GetAttribute("TempStunActive") == true then
		self:_tryEvade()
		return
	end

	if self:_isCombatLocked() then
		return
	end
	if not self._stamina or not self._stamina:TrySpend(MovementConfig.STAMINA_DASH_COST) then
		return
	end

	self:_executeDash(false)
end

function Movement:_executeDash(isEvade: boolean)
	self._lastDashTime = os.clock()
	self._dashBusy = true

	local dir = getDashDirection(self._hrp, self._humanoid)
	local worldDir = getWorldDashVector(self._hrp, self._humanoid, dir)

	local dashTrack = self._dashTracks[dir]
	if dashTrack then
		dashTrack:Play(0.05)
	end

	if isEvade then
		HighlightHelper.AddHighlight(self._character, EVADE_GOLD, EVADE_GOLD)
		playSound("SFX", "Evade")
	else
		HighlightHelper.AddHighlight(self._character, Color3.fromRGB(255, 255, 255))
		if self:_isGrounded() then
			playTorsoMovementSFX(self._character, "DashGround")
		else
			playTorsoMovementSFX(self._character, "DashAir")
		end
	end

	local humanoid = self._humanoid
	local hrp = self._hrp
	local wasAutoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { self._character }

	local elapsed = 0
	local hitWall = false

	local touchConn = nil
	touchConn = hrp.Touched:Connect(function(hit)
		if hitWall or not self._dashBusy then
			return
		end
		if hit.CanCollide and not hit:IsDescendantOf(self._character) then
			hitWall = true
		end
	end)

	while elapsed < MovementConfig.DASH_DURATION and not hitWall and not self._destroyed do
		local step = RunService.RenderStepped:Wait()
		elapsed += step

		local alpha = math.clamp(elapsed / MovementConfig.DASH_DURATION, 0, 1)
		local speed = MovementConfig.DASH_SPEED_START
			+ (MovementConfig.DASH_SPEED_END - MovementConfig.DASH_SPEED_START) * alpha

		local rayResult = workspace:Raycast(
			hrp.Position,
			worldDir * MovementConfig.DASH_WALL_CHECK,
			rayParams
		)
		if rayResult then
			hitWall = true
			break
		end

		local vel = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(worldDir.X * speed, vel.Y, worldDir.Z * speed)
	end

	if touchConn then
		touchConn:Disconnect()
	end

	local vel = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = Vector3.new(vel.X * 0.15, vel.Y, vel.Z * 0.15)

	humanoid.AutoRotate = wasAutoRotate

	if dashTrack and dashTrack.IsPlaying then
		local fadeOut = MovementConfig.DASH_ANIM_FADE_OUT
		local steps = 6
		for step = 1, steps do
			if not dashTrack.IsPlaying then
				break
			end
			dashTrack:AdjustWeight(1 - step / steps)
			task.wait(fadeOut / steps)
		end
		if dashTrack.IsPlaying then
			dashTrack:Stop(fadeOut * 0.5)
		end
	end

	self._dashBusy = false
end

function Movement:_tryDoubleJump()
	if self:_isCombatLocked() then
		return
	end
	if self:_isGrounded() then
		return
	end
	if self._airborneTime < MovementConfig.DOUBLE_JUMP_MIN_AIR_TIME then
		return
	end
	if self._usedDoubleJump then
		return
	end
	if os.clock() < self._doubleJumpCooldownUntil then
		return
	end

	if not self._stamina or not self._stamina:TrySpend(MovementConfig.STAMINA_DOUBLE_JUMP_COST) then
		return
	end

	self._usedDoubleJump = true
	self._suppressJumpSound = true
	self._doubleJumpCooldownUntil = os.clock() + MovementConfig.DOUBLE_JUMP_COOLDOWN

	self:_openDownslamWindow()

	self._humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local vel = self._hrp.AssemblyLinearVelocity
	local boost = MovementConfig.DOUBLE_JUMP_HORIZONTAL_BOOST
	self._hrp.AssemblyLinearVelocity = Vector3.new(
		vel.X * boost,
		MovementConfig.DOUBLE_JUMP_POWER,
		vel.Z * boost
	)

	self._doubleJumpTrack:Play(0.05)
	HighlightHelper.AddHighlight(self._character, Color3.fromRGB(255, 255, 255))
	playSound("SFX", "DoubleJump", "Movement")

	StatusController.Show(self._statusFrame, "Double Jump: ", MovementConfig.DOUBLE_JUMP_COOLDOWN, {
		tickStep = MovementConfig.DOUBLE_JUMP_COOLDOWN_TICK,
		countdownFrom = MovementConfig.DOUBLE_JUMP_COOLDOWN,
	})
end

function Movement:Destroy()
	self._destroyed = true
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	if self._stamina then
		self._stamina:Destroy()
	end
end

local active = nil :: any

local function onCharacter(character: Model)
	if active then
		active:Destroy()
	end
	active = Movement.new(character)
end

if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)
player.CharacterRemoving:Connect(function()
	if active then
		active:Destroy()
		active = nil
	end
end)
