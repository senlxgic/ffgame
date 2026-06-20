--[[
	CoinSpriteManager - Spawns coin sprites when trash is destroyed.
	Server fires to owning player only; client renders and collects.
	Coins visible only to owner, validated on server.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = ReplicatedStorage:WaitForChild("Assets")

local Remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
Remotes.Name = "Remotes"
Remotes.Parent = ReplicatedStorage

local CashRemote = Remotes:FindFirstChild("Cash") or Instance.new("RemoteEvent")
CashRemote.Name = "Cash"
CashRemote.Parent = Remotes

local SpawnCoinRemote = Remotes:FindFirstChild("SpawnCoin") or Instance.new("RemoteEvent")
SpawnCoinRemote.Name = "SpawnCoin"
SpawnCoinRemote.Parent = Remotes

local CollectCoinRemote = Remotes:FindFirstChild("CollectCoin") or Instance.new("RemoteEvent")
CollectCoinRemote.Name = "CollectCoin"
CollectCoinRemote.Parent = Remotes

local COIN_TIMEOUT = 30

local PendingCoins: {[string]: {player: Player, amount: number}} = {}
local coinIdCounter = 0

local function giveCashAndNotify(player: Player, amount: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local cash = leaderstats:FindFirstChild("Cash")
		if cash and cash:IsA("IntValue") then
			cash.Value += amount
			CashRemote:FireClient(player, cash.Value)
		end
	end
end

local function spawnCoins(position: Vector3, player: Player, cashReward: number)
	if cashReward <= 0 then return end

	local coinTemplate = Assets:FindFirstChild("CoinSprite") or Assets:FindFirstChild("coinSprite")
	if not coinTemplate or not coinTemplate:IsA("BasePart") then
		warn("[CoinSpriteManager] No CoinSprite asset found in Assets")
		giveCashAndNotify(player, cashReward)
		return
	end

	-- Formula: min 2, max 15
	local coinCount = math.clamp(math.ceil(cashReward / 5), 2, 15)
	local perCoin = math.floor(cashReward / coinCount)
	local remainder = cashReward - perCoin * coinCount

	local coinAmounts: {number} = {}
	for i = 1, coinCount do
		coinAmounts[i] = perCoin + (i == coinCount and remainder or 0)
	end

	for i = 1, coinCount do
		local amount = coinAmounts[i]
		if amount <= 0 then continue end

		coinIdCounter += 1
		local coinId = "c" .. coinIdCounter .. "_" .. tick()

		PendingCoins[coinId] = { player = player, amount = amount }
		task.delay(COIN_TIMEOUT, function()
			PendingCoins[coinId] = nil
		end)

		local offset = Vector3.new((math.random() - 0.5) * 2, (math.random() - 0.5) * 2, (math.random() - 0.5) * 2)
		SpawnCoinRemote:FireClient(player, coinId, position + offset, amount)
	end
end

CollectCoinRemote.OnServerEvent:Connect(function(player: Player, coinId: string)
	if typeof(coinId) ~= "string" then return end

	local pending = PendingCoins[coinId]
	if not pending then return end

	-- Only the owning player can collect
	if pending.player ~= player then return end

	PendingCoins[coinId] = nil
	giveCashAndNotify(player, pending.amount)
end)

return {
	SpawnCoins = spawnCoins,
	GiveCashAndNotify = giveCashAndNotify,
}
