local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = ReplicatedStorage:WaitForChild("Assets")

local AssetsManager = {}

function AssetsManager.GetAsset(category: string, assetName: string, assetClass: string?): Instance?
	local categoryFolder = Assets:FindFirstChild(category)
	if not categoryFolder then
		warn(`[AssetsManager] Missing category "{category}"`)
		return nil
	end

	local asset = categoryFolder:FindFirstChild(assetName)
	if not asset then
		warn(`[AssetsManager] Missing "{assetName}" in "{category}"`)
		return nil
	end

	if assetClass and not asset:IsA(assetClass) then
		warn(`[AssetsManager] "{assetName}" is not a {assetClass}`)
		return nil
	end

	return asset
end

return AssetsManager
