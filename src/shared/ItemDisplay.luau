--[[
	ItemHolder UI — shows equipped weapon image or grabbable part viewport.
]]

local ItemDisplay = {}

local activeViewportModel: Model? = nil

local function clearFrame(itemFrame: Frame)
	for _, child in itemFrame:GetChildren() do
		if child:IsA("GuiObject") and child ~= itemFrame:FindFirstChild("UIListLayout") then
			child:Destroy()
		end
	end
end

function ItemDisplay.Clear(itemHolder: Frame)
	local itemFrame = itemHolder:FindFirstChild("ItemFrame") :: Frame?
	local weaponName = itemHolder:FindFirstChild("weaponName") :: TextLabel?
	if itemFrame then
		clearFrame(itemFrame)
		itemFrame.Visible = true
	end
	if weaponName then
		weaponName.Text = ""
	end
	activeViewportModel = nil
end

function ItemDisplay.ShowWeapon(itemHolder: Frame, displayName: string, imageId: string?)
	local itemFrame = itemHolder:FindFirstChild("ItemFrame") :: Frame?
	local weaponName = itemHolder:FindFirstChild("weaponName") :: TextLabel?
	if not itemFrame then
		return
	end

	ItemDisplay.Clear(itemHolder)

	if weaponName then
		weaponName.Text = displayName
	end

	if imageId and imageId ~= "" then
		local img = Instance.new("ImageLabel")
		img.Name = "WeaponImage"
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = imageId
		img.ScaleType = Enum.ScaleType.Fit
		img.Parent = itemFrame
	end
end

function ItemDisplay.ShowGrabbable(itemHolder: Frame, part: BasePart)
	local itemFrame = itemHolder:FindFirstChild("ItemFrame") :: Frame?
	local weaponName = itemHolder:FindFirstChild("weaponName") :: TextLabel?
	if not itemFrame then
		return
	end

	ItemDisplay.Clear(itemHolder)

	if weaponName then
		weaponName.Text = part.Name
	end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "GrabbableViewport"
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.Ambient = Color3.fromRGB(200, 200, 200)
	viewport.Parent = itemFrame

	local camera = Instance.new("Camera")
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local clone = part:Clone()
	clone.Anchored = true
	clone.CanCollide = false
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
		end
	end

	local model = Instance.new("Model")
	model.Name = "ViewportGrabbable"
	clone.Parent = model
	model.Parent = viewport
	activeViewportModel = model

	local cf, size = model:GetBoundingBox()
	local maxDim = math.max(size.X, size.Y, size.Z, 0.1)
	local dist = maxDim * 1.35
	camera.CFrame = cf * CFrame.new(dist * 0.6, dist * 0.35, dist)
end

return ItemDisplay
