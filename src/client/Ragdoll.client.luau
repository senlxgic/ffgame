--[[
	Local humanoid state sync for R6 spring ragdoll (IsRagdoll BoolValue).
]]

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local function bindCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local isRagdoll = character:FindFirstChild("IsRagdoll")
	if not isRagdoll or not isRagdoll:IsA("BoolValue") then
		isRagdoll = Instance.new("BoolValue")
		isRagdoll.Name = "IsRagdoll"
		isRagdoll.Value = false
		isRagdoll.Parent = character
	end

	local function applyState()
		if humanoid.Health <= 0 then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
			return
		end

		if isRagdoll.Value then
			humanoid.AutoRotate = false
			humanoid.WalkSpeed = 0
			humanoid.PlatformStand = true
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
		else
			humanoid.PlatformStand = false
			humanoid.AutoRotate = true
			humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
			if humanoid:GetState() == Enum.HumanoidStateType.Physics then
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end
	end

	isRagdoll.Changed:Connect(applyState)
	applyState()
end

local function onCharacter(character: Model?)
	if character then
		bindCharacter(character)
	end
end

onCharacter(player.Character)
player.CharacterAdded:Connect(onCharacter)
