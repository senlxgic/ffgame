--[[
	CoinSprite - Client-only coin display and collection.
	Listens for SpawnCoin from server, creates visual coins, fires CollectCoin on collect.
	SFX plays on client when collected.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetsManager = require(Shared:WaitForChild("AssetsManager"))

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local SpawnCoinRemote = Remotes:WaitForChild("SpawnCoin")
local CollectCoinRemote = Remotes:WaitForChild("CollectCoin")

local Assets = ReplicatedStorage:WaitForChild("Assets")

local COIN_WAIT_TIME = 0.3
local COIN_FOLLOW_SPEED_MIN = 16
local COIN_FOLLOW_SPEED_MAX = 28
local COIN_PITCH_INCREMENT = 0.08
local COIN_PITCH_RESET_DELAY = 3
local TORSO_NAMES = { HumanoidRootPart = true, Torso = true, UpperTorso = true }

local LastCoinCollectTime = 0
local ConsecutiveCoinPitch = 0

local function getTorso(character: Model): BasePart?
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then return hrp end
	local torso = character:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then return torso end
	local upper = character:FindFirstChild("UpperTorso")
	if upper and upper:IsA("BasePart") then return upper end
	return nil
end

local function isTorso(part: BasePart): boolean
	return TORSO_NAMES[part.Name] == true
end

local SoundService = game:GetService("SoundService")

local function playCoinSFX(pitch: number)
	local sfxFolder = Assets:FindFirstChild("SFX")
	local soundTemplate = sfxFolder and (sfxFolder:FindFirstChild("Coin") or sfxFolder:FindFirstChild("coin"))
	if not soundTemplate or not soundTemplate:IsA("Sound") then return end

	local sound = soundTemplate:Clone()
	sound.Pitch = pitch
	sound.Parent = SoundService
	sound:Play()
	task.delay(math.max(1, sound.TimeLength + 0.5), function()
		if sound.Parent then sound:Destroy() end
	end)
end

local MAX_COLLECTED_VFX_ON_TORSO = 2

local function emitCollectedVFX(torso: BasePart)
	local vfxFolder = Assets:FindFirstChild("VFX")
	if not vfxFolder then return end

	local collectedTemplate = vfxFolder:FindFirstChild("Collected")
	if not collectedTemplate or not collectedTemplate:IsA("Attachment") then return end

	-- Limit concurrent VFX to avoid lag
	local existing = {}
	for _, child in torso:GetChildren() do
		if child:IsA("Attachment") and child.Name == "Collected" then
			table.insert(existing, child)
		end
	end
	while #existing >= MAX_COLLECTED_VFX_ON_TORSO do
		existing[1]:Destroy()
		table.remove(existing, 1)
	end

	local att = collectedTemplate:Clone()
	att.Parent = torso

	for _, child in att:GetChildren() do
		if child:IsA("ParticleEmitter") then
			local c = child:GetAttribute("EmitCount")
			child:Emit(typeof(c) == "number" and c or 8)
		end
	end

	task.delay(1.5, function()
		if att.Parent then att:Destroy() end
	end)
end

SpawnCoinRemote.OnClientEvent:Connect(function(coinId: string, position: Vector3, amount: number)
	local coinTemplate = Assets:FindFirstChild("CoinSprite") or Assets:FindFirstChild("coinSprite")
	if not coinTemplate or not coinTemplate:IsA("BasePart") then return end

	local coin = coinTemplate:Clone()
	coin.Name = "Coin_" .. coinId
	coin.CanCollide = false
	coin.CanQuery = false
	coin.Anchored = true
	coin.Position = position
	coin.Parent = workspace

	local speed = COIN_FOLLOW_SPEED_MIN + math.random() * (COIN_FOLLOW_SPEED_MAX - COIN_FOLLOW_SPEED_MIN)
	local collected = false
	local followStarted = false

	local function collect(torso: BasePart)
		if collected then return end
		collected = true

		-- Pitch: increases per consecutive collect, resets after 3s
		local now = tick()
		if now - LastCoinCollectTime > COIN_PITCH_RESET_DELAY then
			ConsecutiveCoinPitch = 0
		end
		ConsecutiveCoinPitch += 1
		LastCoinCollectTime = now

		local pitch = 1 + math.min(ConsecutiveCoinPitch - 1, 10) * COIN_PITCH_INCREMENT
		playCoinSFX(pitch)

		emitCollectedVFX(torso)

		CollectCoinRemote:FireServer(coinId)

		if coin.Parent then
			coin:Destroy()
		end
	end

	-- Only collect when coin touches torso (HumanoidRootPart, Torso, or UpperTorso)
	coin.Touched:Connect(function(hit)
		if collected then return end
		local character = player.Character
		if not character then return end
		if not hit:IsDescendantOf(character) then return end
		if not hit:IsA("BasePart") then return end
		if not isTorso(hit) then return end

		local torso = getTorso(character)
		if torso then
			collect(torso)
		end
	end)

	task.delay(COIN_WAIT_TIME, function()
		if not coin.Parent or collected then return end
		followStarted = true
	end)

	-- Follow toward torso only; collect only on Touched (no proximity collect)
	task.spawn(function()
		while coin.Parent and not collected do
			task.wait()
			if not followStarted then continue end

			local character = player.Character
			if not character then continue end

			local torso = getTorso(character)
			if not torso then continue end

			local dir = (torso.Position - coin.Position).Unit
			coin.CFrame = coin.CFrame + dir * speed * 0.016
		end
	end)
end)
