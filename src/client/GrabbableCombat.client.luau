--[[
	Grabbable tagged parts: pickup, weld display, one-hit swing combat.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local ItemDisplay = require(Shared:WaitForChild("ItemDisplay"))

local Assets = ReplicatedStorage:WaitForChild("Assets")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GrabbablePickup = Remotes:WaitForChild("GrabbablePickup") :: RemoteEvent
local GrabbableDrop = Remotes:WaitForChild("GrabbableDrop") :: RemoteEvent
local GrabbableSwing = Remotes:WaitForChild("GrabbableSwing") :: RemoteEvent

local player = Players.LocalPlayer

local controller = nil
local promptConnections: { [ProximityPrompt]: RBXScriptConnection } = {}

local GrabbableController = {}
GrabbableController.__index = GrabbableController

function GrabbableController.new(character: Model, itemHolder: Frame)
	local self = setmetatable({}, GrabbableController)

	self._character = character
	self._humanoid = character:WaitForChild("Humanoid") :: Humanoid
	self._animator = self._humanoid:WaitForChild("Animator") :: Animator
	self._itemHolder = itemHolder
	self._equippedPart = nil
	self._swinging = false
	self._connections = {}
	self._destroyed = false

	local anim = Instance.new("Animation")
	anim.AnimationId = CombatConfig.GRABBABLE_ANIM_ID
	self._swingTrack = self._animator:LoadAnimation(anim)
	self._swingTrack.Priority = Enum.AnimationPriority.Action2

	self._character:GetAttributeChangedSignal("HasGrabbable"):Connect(function()
		self:_syncEquippedState()
	end)

	self:_bindInput()
	self:_setupTaggedParts()
	return self
end

function GrabbableController:_addConnection(conn: RBXScriptConnection)
	table.insert(self._connections, conn)
end

function GrabbableController:_syncEquippedState()
	if self._character:GetAttribute("HasGrabbable") ~= true then
		self._equippedPart = nil
		local fists = require(Shared:WaitForChild("WeaponData"))
		local entry = fists.Get(fists.GetDefaultMeleeId())
		if entry then
			ItemDisplay.ShowWeapon(self._itemHolder, entry.Name, entry.ImageId)
		end
		return
	end

	for _, desc in workspace:GetDescendants() do
		if desc:IsA("BasePart") and desc:GetAttribute("EquippedBy") == self._character.Name then
			self._equippedPart = desc
			ItemDisplay.ShowGrabbable(self._itemHolder, desc)
			return
		end
	end
end

function GrabbableController:_setupTaggedParts()
	local function attachPrompt(part: BasePart)
		if part:FindFirstChild("GrabbablePrompt") then
			return
		end

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GrabbablePrompt"
		prompt.ActionText = "Pick up"
		prompt.ObjectText = part.Name
		prompt.MaxActivationDistance = CombatConfig.GRABBABLE_PICKUP_RANGE
		prompt.RequiresLineOfSight = false
		prompt.Parent = part

		promptConnections[prompt] = prompt.Triggered:Connect(function(triggerPlayer)
			if triggerPlayer ~= player or self._destroyed then
				return
			end
			if self._character:GetAttribute("HasGrabbable") == true then
				return
			end
			GrabbablePickup:FireServer(part)
			task.defer(function()
				self:_syncEquippedState()
			end)
		end)
	end

	for _, part in CollectionService:GetTagged(CombatConfig.GRABBABLE_TAG) do
		if part:IsA("BasePart") then
			attachPrompt(part)
		end
	end

	CollectionService:GetInstanceAddedSignal(CombatConfig.GRABBABLE_TAG):Connect(function(instance)
		if instance:IsA("BasePart") then
			attachPrompt(instance)
		end
	end)
end

function GrabbableController:_playSwingSound()
	local torso = self._character:FindFirstChild("Torso") or self._character:FindFirstChild("HumanoidRootPart")
	local template = Assets:FindFirstChild("SFX") and Assets.SFX:FindFirstChild("Swing")
	if torso and template and template:IsA("Sound") then
		local s = template:Clone()
		s.Parent = torso
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
	end
end

function GrabbableController:_trySwing()
	if self._destroyed or self._swinging then
		return
	end
	if self._character:GetAttribute("HasGrabbable") ~= true then
		return
	end
	if self._character:GetAttribute("RagdollActive") == true then
		return
	end

	self._swinging = true
	self:_playSwingSound()
	self._swingTrack:Play(0.1)
	GrabbableSwing:FireServer()

	task.delay(CombatConfig.GRABBABLE_SWING_COOLDOWN, function()
		self._swinging = false
	end)
end

function GrabbableController:_bindInput()
	self:_addConnection(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or self._destroyed then
			return
		end
		local isClick = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if isClick and self._character:GetAttribute("HasGrabbable") == true then
			self:_trySwing()
		end
	end))

	self:_addConnection(GrabbableDrop.OnClientEvent:Connect(function()
		self._equippedPart = nil
		local weaponData = require(Shared:WaitForChild("WeaponData"))
		local entry = weaponData.Get(weaponData.GetDefaultMeleeId())
		if entry then
			ItemDisplay.ShowWeapon(self._itemHolder, entry.Name, entry.ImageId)
		end
	end))
end

function GrabbableController:Destroy()
	self._destroyed = true
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
end

local function onCharacter(character: Model)
	if controller then
		controller:Destroy()
	end

	local playerGui = player:WaitForChild("PlayerGui")
	local main = playerGui:WaitForChild("Main") :: ScreenGui
	local canvas = main:WaitForChild("Canvas") :: Frame
	local itemHolder = canvas:WaitForChild("ItemHolder") :: Frame

	controller = GrabbableController.new(character, itemHolder)
end

if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)
