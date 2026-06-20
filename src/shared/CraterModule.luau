--[[
	Crater Module
	Creates craters in the ground with matching terrain texture
	Reusable for different skills
]]

local CraterModule = {}

local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

-- Detect what part/mesh the character is standing on
function CraterModule.GetGroundMaterial(position: Vector3, characterToIgnore: Model?): (BrickColor, Enum.Material, CFrame, {any})
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Blacklist

	-- Add character to filter if provided
	local filterList = {}
	if characterToIgnore then
		table.insert(filterList, characterToIgnore)
	end
	params.FilterDescendantsInstances = filterList

	local raycast = workspace:Raycast(position + Vector3.new(0, 1, 0), Vector3.new(0, -200, 0), params)

	if raycast and raycast.Instance then
		local part = raycast.Instance
		local brickColor = part.BrickColor

		-- Get texture info
		local textureId = ""
		local textures = {}

		-- Check for decals/textures on the part
		for _, decal in pairs(part:GetChildren()) do
			if decal:IsA("Texture") or decal:IsA("Decal") then
				table.insert(textures, {
					Class = decal.ClassName,
					Texture = decal.Texture,
					Face = decal.Face,
					Transparency = decal.Transparency
				})
			end
		end

		-- If it's a mesh, try to get the texture
		if part:FindFirstChildOfClass("SpecialMesh") then
			local mesh = part:FindFirstChildOfClass("SpecialMesh")
			textureId = mesh.TextureId
		end

		return brickColor, part.Material, part.CFrame, textures
	end

	-- Default fallback
	return BrickColor.new("Brown"), Enum.Material.Ground, CFrame.new(), {}
end

-- Create crater effect
function CraterModule.CreateCrater(position: Vector3, radius: number, damageRadius: number, duration: number, characterToIgnore: Model?): {any}
	duration = duration or 10 -- Default 10 seconds
	local craterGroup = Instance.new("Folder")
	craterGroup.Name = "Crater"
	craterGroup.Parent = workspace

	-- Get ground material
	local brickColor, material, groundCFrame, textures = CraterModule.GetGroundMaterial(position, characterToIgnore)

	-- Create crater pieces in a circle pattern
	local craterPieces = {}
	local segments = 16 -- Number of crater pieces

	for i = 1, segments do
		local angle = (i / segments) * math.pi * 2
		local distance = radius * (0.7 + math.random() * 0.3) -- Random distance for natural look

		local offset = Vector3.new(
			math.cos(angle) * distance,
			0,
			math.sin(angle) * distance
		)

		local craterPart = Instance.new("Part")
		craterPart.Name = "CraterPiece"
		craterPart.Size = Vector3.new(
			math.random(3, 6),
			math.random(3, 6),
			math.random(3, 6)
		)
		craterPart.BrickColor = brickColor
		craterPart.Material = material
		craterPart.Anchored = true
		craterPart.CanCollide = false

		-- Store starting position
		local startPosition = position + offset
		local finalRotation = CFrame.Angles(math.random(-45, 45), math.random(0, 360), math.random(-45, 45))

		-- Start below ground
		craterPart.CFrame = CFrame.new(startPosition + Vector3.new(0, -2, 0)) * finalRotation
		craterPart.Transparency = 1
		craterPart.Parent = craterGroup

		-- Copy textures/decals from ground
		for _, textureData in pairs(textures) do
			local decal = Instance.new(textureData.Class)
			decal.Texture = textureData.Texture
			decal.Face = textureData.Face
			decal.Transparency = textureData.Transparency
			decal.Parent = craterPart
		end

		-- Animate: pop up (with fade in)
		local popUpTween = TweenService:Create(craterPart, TweenInfo.new(0.4, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(startPosition + Vector3.new(0, math.random(2, 4), 0)) * finalRotation,
			Transparency = 0
		})

		-- Animate: sink down to be partially embedded in ground
		local sinkDownTween = TweenService:Create(craterPart, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(startPosition - Vector3.new(0, craterPart.Size.Y * 0.6, 0)) * finalRotation
		})

		-- Play animation sequence
		popUpTween.Completed:Connect(function()
			task.wait(0.2) -- Brief pause at peak
			sinkDownTween:Play()
		end)

		popUpTween:Play()

		table.insert(craterPieces, craterPart)
	end

	-- Clean up crater after animation sequence completes
	task.spawn(function()
		-- Wait for all animations to complete (pop up + sink down = 0.8 seconds)
		task.wait(0.8)

		-- Then wait the remaining duration
		task.wait(duration - 0.8)

		-- Fade out pieces
		for _, piece in pairs(craterPieces) do
			if piece.Parent then
				-- Create fade out tween
				local fadeTween = TweenService:Create(piece, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Transparency = 1
				})
				fadeTween:Play()

				fadeTween.Completed:Connect(function()
					piece:Destroy()
				end)
			end
		end

		task.wait(0.5) -- Wait for fade out
		craterGroup:Destroy()
	end)

	return {
		Group = craterGroup,
		Position = position,
		Radius = radius,
		DamageRadius = damageRadius,
		Pieces = craterPieces,
		Duration = duration
	}
end

-- Create simple crater (just a hole in the ground)
function CraterModule.CreateSimpleCrater(position: Vector3, radius: number, depth: number, duration: number): BasePart
	duration = duration or 10

	local brickColor, material, _ = CraterModule.GetGroundMaterial(position)

	local crater = Instance.new("Part")
	crater.Name = "Crater"
	crater.Size = Vector3.new(radius * 4, depth, radius * 4)
	crater.BrickColor = brickColor
	crater.Material = material
	crater.Anchored = true
	crater.CanCollide = false
	crater.CFrame = CFrame.new(position.X, position.Y - depth/2, position.Z)
	crater.Parent = workspace

	-- Clean up after duration
	task.delay(duration, function()
		crater:Destroy()
	end)

	return crater
end

return CraterModule

