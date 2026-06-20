--[[
	Client combat visuals (highlights, stun anim, slam VFX).
	Server applies physics via CharacterEffects.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local HighlightHelper = require(Shared:WaitForChild("HighlightHelper"))

local Assets = ReplicatedStorage:WaitForChild("Assets")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CombatEffect = Remotes:WaitForChild("CombatEffect") :: RemoteEvent
local SlamVFX = Remotes:WaitForChild("SlamVFX") :: RemoteEvent
local GrabbableHitFX = Remotes:WaitForChild("GrabbableHitFX") :: RemoteEvent

local stunTracks: { [Model]: AnimationTrack } = {}
local rng = Random.new()

local function playCombatSound(character: Model, soundName: string)
	local sfx = Assets:FindFirstChild("SFX")
	local combat = sfx and sfx:FindFirstChild("Combat")
	local template = combat and combat:FindFirstChild(soundName)
	if not template or not template:IsA("Sound") then
		return
	end

	local root = character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head")
	if not root then
		return
	end

	local sound = template:Clone()
	sound.Parent = root
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

local function getLongStunTrack(character: Model): AnimationTrack?
	local cached = stunTracks[character]
	if cached then
		return cached
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end

	local animation = Instance.new("Animation")
	animation.AnimationId = CombatConfig.LONG_STUN_ANIM_ID
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action4
	stunTracks[character] = track
	return track
end

local function addYellowStunHighlight(character: Model)
	local existing = character:FindFirstChild("SkillHighlight")
	if existing then
		existing:Destroy()
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "SkillHighlight"
	highlight.OutlineColor = Color3.fromRGB(255, 255, 160)
	highlight.OutlineTransparency = 0.35
	highlight.FillColor = Color3.fromRGB(255, 255, 140)
	highlight.FillTransparency = 0.55
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = character

	task.delay(CombatConfig.LONG_STUN_DURATION, function()
		if highlight.Parent then
			highlight:Destroy()
		end
	end)
end

local function playSlamVFX(worldPosition: Vector3)
	local vfxFolder = Assets:FindFirstChild("VFX")
	local slamTemplate = vfxFolder and vfxFolder:FindFirstChild("Slam")
	if not slamTemplate or not slamTemplate:IsA("Attachment") then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Name = "SlamVFXAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(worldPosition)
	anchor.Parent = workspace

	local attachment = slamTemplate:Clone()
	attachment.Parent = anchor

	local emitters: { ParticleEmitter } = {}
	if attachment:IsA("ParticleEmitter") then
		table.insert(emitters, attachment)
	end
	for _, desc in attachment:GetDescendants() do
		if desc:IsA("ParticleEmitter") then
			table.insert(emitters, desc)
		end
	end

	local function burstEmitter(emitter: ParticleEmitter)
		local count = emitter:GetAttribute("EmitCount")
		if typeof(count) ~= "number" then
			count = math.max(emitter.Rate * 0.15, 18)
		end
		emitter:Emit(count)
	end

	for _, emitter in emitters do
		burstEmitter(emitter)
	end

	Debris:AddItem(anchor, CombatConfig.SLAM_VFX_LIFETIME)
end

CombatEffect.OnClientEvent:Connect(function(
	targetPlayer: Player?,
	targetCharacter: Model,
	effectName: string,
	duration: number
)
	if not targetCharacter or not targetCharacter.Parent then
		return
	end

	if effectName == "NormalStun" then
		HighlightHelper.DamageHighlight(targetCharacter, Color3.fromRGB(255, 50, 50))
	elseif effectName == "LongStun" then
		addYellowStunHighlight(targetCharacter)
		playCombatSound(targetCharacter, "Stunned")
		local track = getLongStunTrack(targetCharacter)
		if track then
			track:Play(0.05)
			task.delay(duration, function()
				if track.IsPlaying then
					track:Stop(0.1)
				end
			end)
		end
	elseif effectName == "Ragdoll" then
		HighlightHelper.DamageHighlight(targetCharacter, Color3.fromRGB(255, 80, 80))
	elseif effectName == "TempStun" then
		HighlightHelper.DamageHighlight(targetCharacter, Color3.fromRGB(255, 100, 100))
	elseif effectName == "VictimHit" then
		local lightRed = Color3.fromRGB(255, 120, 120)
		HighlightHelper.DamageHighlight(targetCharacter, lightRed)

		local humanoid = targetCharacter:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator then
			local ids = CombatConfig.M1_HIT_REACT_ANIM_IDS
			local animation = Instance.new("Animation")
			animation.AnimationId = ids[rng:NextInteger(1, #ids)]
			local track = animator:LoadAnimation(animation)
			track.Priority = Enum.AnimationPriority.Action3
			track:Play(0.08)
		end
	end
end)

GrabbableHitFX.OnClientEvent:Connect(function(worldPosition: Vector3, victimCharacter: Model)
		if typeof(worldPosition) ~= "Vector3" then
			return
		end

		local vfxFolder = Assets:FindFirstChild("VFX")
		local breakTemplate = vfxFolder and vfxFolder:FindFirstChild("Break")
		if breakTemplate and breakTemplate:IsA("Attachment") then
			local torso = victimCharacter and (
				victimCharacter:FindFirstChild("Torso") or victimCharacter:FindFirstChild("HumanoidRootPart")
			)
			local parent = torso or workspace
			local attachment = breakTemplate:Clone()
			attachment.Parent = parent
			for _, desc in attachment:GetDescendants() do
				if desc:IsA("ParticleEmitter") then
					local count = desc:GetAttribute("EmitCount")
					if typeof(count) ~= "number" then
						count = math.max(desc.Rate, 14)
					end
					desc:Emit(count)
				end
			end
			Debris:AddItem(attachment, 4)
		end

		if victimCharacter then
			playCombatSound(victimCharacter, "downslam")
			playCombatSound(victimCharacter, "PunchMeat2")
		end
end)

SlamVFX.OnClientEvent:Connect(function(worldPosition: Vector3, _attackerCharacter: Model)
	if typeof(worldPosition) ~= "Vector3" then
		return
	end
	playSlamVFX(worldPosition)
end)

Players.PlayerRemoving:Connect(function(player)
	local character = player.Character
	if character then
		stunTracks[character] = nil
	end
end)
