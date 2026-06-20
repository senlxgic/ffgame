--[[
	R6 active ragdoll (spring constraints + neck ball socket).
	Based on CompletedLoop / Nickk spring ragdoll approach.
]]

local PhysicsService = game:GetService("PhysicsService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))

local RagdollR6 = {}

local COLLIDER_GROUP = "FFARagdollCollider"
local ragdollInstanceNames = {
	RagdollAttachment = true,
	RagdollSpring = true,
	RagdollBallSocket = true,
	ColliderPart = true,
}

local attachmentCFrames = {
	["Neck"] = {
		CFrame.new(0, 1, 0, 0, -1, 0, 1, 0, 0, 0, 0, 1),
		CFrame.new(0, -0.5, 0, 0, -1, 0, 1, 0, 0, 0, 0, 1),
	},
	["Left Shoulder"] = {
		CFrame.new(-1.5, 0.6, -0.6, -1, 0, 0, 0, -1, 0, 0, 0, 1),
		CFrame.new(0.2, 0.75, 0, -1, 0, 0, 0, -1, 0, 0, 0, 1),
	},
	["Right Shoulder"] = {
		CFrame.new(1.5, 0.6, -0.6, 1, 0, 0, 0, 1, 0, 0, 0, 1),
		CFrame.new(-0.2, 0.75, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1),
	},
	["Left Hip"] = {
		CFrame.new(-0.7, -0.5, -0.7, 0, 1, 0, -1, 0, 0, 0, 0, 1),
		CFrame.new(0, 1, 0, 0, 1, 0, -1, 0, 0, 0, 0, 1),
	},
	["Right Hip"] = {
		CFrame.new(0.7, -0.5, -0.7, 0, 1, 0, -1, 0, 0, 0, 0, 1),
		CFrame.new(0, 1, 0, 0, 1, 0, -1, 0, 0, 0, 0, 1),
	},
}

local collisionRegistered = false

local function ensureCollisionGroup()
	if collisionRegistered then
		return
	end
	collisionRegistered = true
	pcall(function()
		PhysicsService:RegisterCollisionGroup(COLLIDER_GROUP)
		PhysicsService:CollisionGroupSetCollidable(COLLIDER_GROUP, COLLIDER_GROUP, false)
	end)
end

local function getTorso(character: Model): BasePart?
	return character:FindFirstChild("Torso") :: BasePart?
end

local function getAssemblyRootPart(character: Model): BasePart?
	local torso = getTorso(character)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local part = torso or hrp
	if part then
		return part.AssemblyRootPart
	end
	return nil
end

local function getImpulseParts(character: Model): { BasePart }
	local parts = {}
	local torso = getTorso(character)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if torso then
		table.insert(parts, torso)
	end
	if hrp and hrp ~= torso then
		table.insert(parts, hrp)
	end
	local root = getAssemblyRootPart(character)
	if root and not table.find(parts, root) then
		table.insert(parts, root)
	end
	return parts
end

local function getIsRagdollValue(character: Model): BoolValue
	local existing = character:FindFirstChild("IsRagdoll")
	if existing and existing:IsA("BoolValue") then
		return existing
	end
	local value = Instance.new("BoolValue")
	value.Name = "IsRagdoll"
	value.Value = false
	value.Parent = character
	return value
end

local function createColliderPart(part: BasePart)
	if not part or part:FindFirstChild("ColliderPart") then
		return
	end

	ensureCollisionGroup()

	local collider = Instance.new("Part")
	collider.Name = "ColliderPart"
	collider.Size = part.Size / 1.7
	collider.Massless = true
	collider.CFrame = part.CFrame
	collider.Transparency = 1
	collider.CanQuery = false
	collider.CanTouch = true
	collider.CanCollide = true
	pcall(function()
		PhysicsService:SetPartCollisionGroup(collider, COLLIDER_GROUP)
	end)

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = collider
	weld.Part1 = part
	weld.Parent = collider

	collider.Parent = part
end

function RagdollR6.ReplaceJoints(character: Model)
	local torso = getTorso(character)
	if not torso then
		return false
	end

	ensureCollisionGroup()

	local springs = CombatConfig.RAGDOLL_SPRINGS

	for _, motor in character:GetDescendants() do
		if motor:IsA("Motor6D") then
		local frames = attachmentCFrames[motor.Name]
		if frames and (motor.Part0 == torso or motor.Part1 == torso) then

		motor.Enabled = false

		local a0 = Instance.new("Attachment")
		local a1 = Instance.new("Attachment")
		a0.CFrame = frames[1]
		a1.CFrame = frames[2]
		a0.Name = "RagdollAttachment"
		a1.Name = "RagdollAttachment"
		a0.Parent = motor.Part0
		a1.Parent = motor.Part1

		createColliderPart(motor.Part1)

		if motor.Name == "Neck" then
			local ballSocket = Instance.new("BallSocketConstraint")
			ballSocket.Attachment0 = a0
			ballSocket.Attachment1 = a1
			ballSocket.Name = "RagdollBallSocket"
			ballSocket.LimitsEnabled = true
			ballSocket.UpperAngle = 90
			ballSocket.TwistLimitsEnabled = true
			ballSocket.TwistLowerAngle = -45
			ballSocket.TwistUpperAngle = 45
			ballSocket.Parent = motor.Parent
		else
			local spring = Instance.new("SpringConstraint")
			spring.Attachment0 = a0
			spring.Attachment1 = a1
			spring.Name = "RagdollSpring"
			spring.Stiffness = springs.Stiffness
			spring.Damping = springs.Damping
			spring.Coils = 1
			spring.MaxForce = springs.MaxForce
			spring.LimitsEnabled = true

			if motor.Name == "Left Shoulder" or motor.Name == "Right Shoulder" then
				spring.MaxLength = springs.ArmMax
				spring.MinLength = springs.ArmMin
			elseif motor.Name == "Left Hip" or motor.Name == "Right Hip" then
				spring.MaxLength = springs.LegMax
				spring.MinLength = springs.LegMin
			else
				spring.MaxLength = springs.HeadMax
				spring.MinLength = springs.HeadMin
			end

			spring.Parent = motor.Parent
		end
		end
		end
	end

	return true
end

function RagdollR6.ResetJoints(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health < 1 then
		return
	end

	for _, instance in character:GetDescendants() do
		if ragdollInstanceNames[instance.Name] then
			instance:Destroy()
		elseif instance:IsA("Motor6D") then
			instance.Enabled = true
		end
	end
end

function RagdollR6.Enable(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso = getTorso(character)
	if not humanoid or not torso then
		return false
	end

	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = true
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.PlatformStand = true

	for _, track in humanoid:GetPlayingAnimationTracks() do
		track:Stop(0.05)
	end

	RagdollR6.ReplaceJoints(character)

	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = getTorso(character)
	if hrp then
		hrp.Anchored = false
	end
	if torso then
		torso.Anchored = false
	end

	getIsRagdollValue(character).Value = true
	return true
end

function RagdollR6.Disable(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	getIsRagdollValue(character).Value = false

	RagdollR6.ResetJoints(character)

	if humanoid and humanoid.Health > 0 then
		humanoid.PlatformStand = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		humanoid.AutoRotate = true
		humanoid.JumpPower = 50
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

function RagdollR6.ApplyImpulse(character: Model, direction: Vector3, power: number, upwardBoost: number?)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	else
		flat = flat.Unit
	end

	local up = upwardBoost or CombatConfig.DOWNSLAM_KNOCKBACK_UP
	local velocity = flat * power + Vector3.new(0, up, 0)

	local parts = getImpulseParts(character)
	if #parts == 0 then
		return
	end

	for _, part in parts do
		part.Anchored = false
		part.AssemblyLinearVelocity = velocity
	end

	local root = getAssemblyRootPart(character) or parts[1]
	local mass = math.max(root.AssemblyMass, 1)
	root:ApplyImpulse(velocity * mass)

	task.defer(function()
		for _, part in getImpulseParts(character) do
			if part.Parent then
				part.AssemblyLinearVelocity = velocity
			end
		end
	end)

	task.delay(0.05, function()
		for _, part in getImpulseParts(character) do
			if part.Parent then
				part.AssemblyLinearVelocity = velocity
			end
		end
	end)
end

return RagdollR6
