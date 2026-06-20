local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatHitbox = require(Shared:WaitForChild("CombatHitbox"))
local CharacterEffects = require(Shared:WaitForChild("CharacterEffects"))
local CraterModule = require(Shared:WaitForChild("CraterModule"))
local GrabbableCombat = require(Shared:WaitForChild("GrabbableCombat"))

local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local function getOrCreateRemote(name: string): RemoteEvent
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotes
	end
	return r :: RemoteEvent
end

local DownslamImpact = getOrCreateRemote("DownslamImpact")
local CombatEffect = getOrCreateRemote("CombatEffect")
local SlamVFX = getOrCreateRemote("SlamVFX")
local MeleeSwing = getOrCreateRemote("MeleeSwing")
local MeleeHitResult = getOrCreateRemote("MeleeHitResult")
local GrabbablePickup = getOrCreateRemote("GrabbablePickup")
local GrabbableDrop = getOrCreateRemote("GrabbableDrop")
local GrabbableSwing = getOrCreateRemote("GrabbableSwing")
local GrabbableHitFX = getOrCreateRemote("GrabbableHitFX")
local EvadeActivate = getOrCreateRemote("EvadeActivate")
local EvadeConfirmed = getOrCreateRemote("EvadeConfirmed")

local lastDownslam: { [Player]: number } = {}
local lastMelee: { [Player]: number } = {}
local lastGrabbableSwing: { [Player]: number } = {}
local equippedGrabbable: { [Player]: BasePart? } = {}

local function getHRP(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getMeleeHitboxCFrame(character: Model, comboIndex: number): (CFrame?, Vector3?)
	local data = CombatConfig.M1_COMBO[comboIndex]
	local hrp = getHRP(character)
	if not data or not hrp then
		return nil, nil
	end
	return hrp.CFrame * CFrame.new(data.HitboxOffset), data.HitboxSize
end

local function processMeleeHit(attacker: Player, comboIndex: number): boolean
	local character = attacker.Character
	if not character or character:GetAttribute("HasGrabbable") == true then
		return false
	end
	if CharacterEffects.IsMovementLocked(character) then
		return false
	end

	local boxCFrame, boxSize = getMeleeHitboxCFrame(character, comboIndex)
	if not boxCFrame then
		return false
	end

	local data = CombatConfig.M1_COMBO[comboIndex]
	local hrp = getHRP(character)
	if not hrp or not data then
		return false
	end

	local hits = CombatHitbox.GetCharactersInBox(boxCFrame, boxSize, character)
	local hitSomeone = false

	for _, hit in hits do
		if hit.Character ~= character then
			hitSomeone = true
			if comboIndex == 3 then
				CharacterEffects.ApplyVictimHit(hit.Character, character, CombatConfig.M1_DAMAGE_FINISHER, {
					Finisher = true,
					RagdollDuration = CombatConfig.DOWNSLAM_RAGDOLL_DURATION,
				})
			else
				CharacterEffects.ApplyMeleeVictimHit(hit.Character, CombatConfig.M1_DAMAGE_LIGHT)
			end
		end
	end

	return hitSomeone
end

local function weldGrabbable(character: Model, part: BasePart): boolean
	local arm = character:FindFirstChild("Right Arm") or character:FindFirstChild("RightHand")
	if not arm or not arm:IsA("BasePart") then
		return false
	end

	part.Anchored = false
	part.Massless = true
	part:SetAttribute("EquippedBy", character.Name)
	for _, desc in part:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			desc.Massless = true
		end
	end
	part.CanCollide = false
	part.CanTouch = false

	local weld = Instance.new("Weld")
	weld.Name = "GrabbableWeld"
	weld.Part0 = arm
	weld.Part1 = part
	weld.C0 = CFrame.new(0, -0.5, -0.5)
	weld.C1 = CFrame.identity
	weld.Parent = part

	return true
end

local function clearGrabbable(player: Player, destroyPart: boolean)
	local part = equippedGrabbable[player]
	if part and part.Parent then
		local weld = part:FindFirstChild("GrabbableWeld")
		if weld then
			weld:Destroy()
		end
		if destroyPart then
			part:Destroy()
		else
			part:SetAttribute("EquippedBy", nil)
		end
	end
	equippedGrabbable[player] = nil
	local character = player.Character
	if character then
		character:SetAttribute("HasGrabbable", false)
	end
end

local function processGrabbableSwing(player: Player): boolean
	local character = player.Character
	local part = equippedGrabbable[player]
	if not character or not part or not part.Parent then
		return false
	end

	local hrp = getHRP(character)
	if not hrp then
		return false
	end

	local boxCFrame = part.CFrame * CFrame.new(0, 0, -part.Size.Z * 0.5 - 1)
	local hits = CombatHitbox.GetCharactersInBox(boxCFrame, CombatConfig.GRABBABLE_HITBOX_SIZE, character)
	local hitSomeone = false
	local knockDir = -hrp.CFrame.LookVector

	for _, hit in hits do
		if hit.Character ~= character then
			hitSomeone = true
			local damage = GrabbableCombat.GetDamage(part)
			CharacterEffects.ApplyVictimHit(hit.Character, character, damage, {
				Finisher = true,
				RagdollDuration = CombatConfig.GRABBABLE_RAGDOLL_DURATION,
				KnockbackPower = GrabbableCombat.GetKnockbackPower(part),
				KnockbackUp = GrabbableCombat.GetKnockbackUp(part),
			})

			local torso = hit.Character:FindFirstChild("Torso") or hit.Character:FindFirstChild("HumanoidRootPart")
			if torso then
				GrabbableHitFX:FireAllClients(torso.Position, hit.Character)
			end
		end
	end

	if hitSomeone and GrabbableCombat.GetLifetime(part) <= 1 then
		clearGrabbable(player, true)
		GrabbableDrop:FireClient(player)
	end

	return hitSomeone
end

local function processDownslam(attacker: Player, impactPosition: Vector3)
	local character = attacker.Character
	if not character then
		return
	end

	local hrp = getHRP(character)
	if not hrp then
		return
	end

	if (hrp.Position - impactPosition).Magnitude > CombatConfig.DOWNSLAM_MAX_REPORT_DISTANCE then
		return
	end

	local groundPos = CombatHitbox.GetGroundPosition(impactPosition, character)
	if not groundPos then
		groundPos = impactPosition
	end

	SlamVFX:FireAllClients(groundPos, character)

	CraterModule.CreateCrater(
		groundPos,
		CombatConfig.DOWNSLAM_CRATER_RADIUS,
		CombatConfig.DOWNSLAM_CRATER_DAMAGE_RADIUS,
		CombatConfig.DOWNSLAM_CRATER_DURATION,
		character
	)

	local hitboxCFrame = CFrame.new(groundPos + Vector3.new(0, CombatConfig.DOWNSLAM_HITBOX_SIZE.Y * 0.25, 0))
	local hits = CombatHitbox.GetCharactersInBox(hitboxCFrame, CombatConfig.DOWNSLAM_HITBOX_SIZE, character)
	local knockbackDir = -hrp.CFrame.LookVector

	for _, hit in hits do
		if hit.Character ~= character then
			CharacterEffects.RagdollWithKnockback(
				hit.Character,
				CombatConfig.DOWNSLAM_RAGDOLL_DURATION,
				knockbackDir,
				CombatConfig.DOWNSLAM_KNOCKBACK_POWER,
				CombatConfig.DOWNSLAM_KNOCKBACK_UP
			)
		end
	end
end

MeleeSwing.OnServerEvent:Connect(function(player: Player, comboIndex: number)
	if typeof(comboIndex) ~= "number" then
		return
	end
	comboIndex = math.clamp(math.floor(comboIndex), 1, 3)

	local character = player.Character
	if not character then
		return
	end
	if CharacterEffects.IsOnM1Cooldown(character) then
		return
	end

	local now = os.clock()
	if lastMelee[player] and now - lastMelee[player] < CombatConfig.M1_ATTACK_COOLDOWN then
		return
	end
	lastMelee[player] = now

	local didHit = processMeleeHit(player, comboIndex)
	local startedCooldown = comboIndex == 3
	if startedCooldown then
		CharacterEffects.StartM1Cooldown(character)
	end
	MeleeHitResult:FireClient(player, comboIndex, didHit, startedCooldown)
end)

GrabbablePickup.OnServerEvent:Connect(function(player: Player, part: BasePart)
	if not part or not part:IsA("BasePart") or not part.Parent then
		return
	end
	if not CollectionService:HasTag(part, CombatConfig.GRABBABLE_TAG) then
		return
	end
	if equippedGrabbable[player] then
		return
	end

	local character = player.Character
	local hrp = character and getHRP(character)
	if not hrp or (hrp.Position - part.Position).Magnitude > CombatConfig.GRABBABLE_PICKUP_RANGE then
		return
	end

	if weldGrabbable(character, part) then
		equippedGrabbable[player] = part
		character:SetAttribute("HasGrabbable", true)
	end
end)

GrabbableDrop.OnServerEvent:Connect(function(player: Player)
	clearGrabbable(player, false)
end)

GrabbableSwing.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if lastGrabbableSwing[player] and now - lastGrabbableSwing[player] < CombatConfig.GRABBABLE_SWING_COOLDOWN then
		return
	end
	lastGrabbableSwing[player] = now
	processGrabbableSwing(player)
end)

EvadeActivate.OnServerEvent:Connect(function(player: Player)
	local character = player.Character
	if not character then
		return
	end
	if character:GetAttribute("TempStunActive") ~= true then
		return
	end
	if CharacterEffects.IsEvadeOnCooldown(character) then
		return
	end

	CharacterEffects.ClearTempStun(character)
	CharacterEffects.StartEvadeCooldown(character)
	EvadeConfirmed:FireClient(player)
end)

DownslamImpact.OnServerEvent:Connect(function(player: Player, impactPosition: Vector3)
	if typeof(impactPosition) ~= "Vector3" then
		return
	end

	local now = os.clock()
	if lastDownslam[player] and now - lastDownslam[player] < 0.35 then
		return
	end
	lastDownslam[player] = now

	processDownslam(player, impactPosition)
end)

Players.PlayerRemoving:Connect(function(player)
	lastDownslam[player] = nil
	lastMelee[player] = nil
	lastGrabbableSwing[player] = nil
	clearGrabbable(player, false)
end)

local function onCharacter(character: Model)
	local flag = character:FindFirstChild("IsRagdoll")
	if not flag then
		flag = Instance.new("BoolValue")
		flag.Name = "IsRagdoll"
		flag.Value = false
		flag.Parent = character
	end

	character:SetAttribute("HasGrabbable", false)
	character:SetAttribute("M1CooldownUntil", 0)
	character:SetAttribute("TempStunActive", false)
	character:SetAttribute("M1Attacking", false)
	character:SetAttribute("EvadeCooldownUntil", 0)

	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			CharacterEffects.CleanupCharacter(character)
		end
	end)
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(character)
		clearGrabbable(player, false)
	end)
	if player.Character then
		onCharacter(player.Character)
	end
end)

for _, player in Players:GetPlayers() do
	if player.Character then
		onCharacter(player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
end

print("[ffagame] Combat server ready")
