local CombatHitbox = {}

-- Returns unique characters whose parts overlap an axis-aligned box.
function CombatHitbox.GetCharactersInBox(
	boxCFrame: CFrame,
	boxSize: Vector3,
	ignoreCharacter: Model?
)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.RespectCanCollide = false

	local ignoreList = {}
	if ignoreCharacter then
		table.insert(ignoreList, ignoreCharacter)
	end
	overlap.FilterDescendantsInstances = ignoreList

	local parts = workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlap)
	local seen: { [Model]: boolean } = {}
	local results = {}

	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				seen[model] = true
				table.insert(results, {
					Character = model,
					Humanoid = humanoid,
				})
			end
		end
	end

	return results
end

-- Raycast down to place a world point on the ground (for craters / slams).
function CombatHitbox.GetGroundPosition(
	worldPosition: Vector3,
	ignoreCharacter: Model?,
	maxDistance: number?
): Vector3?
	maxDistance = maxDistance or 64

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	if ignoreCharacter then
		params.FilterDescendantsInstances = { ignoreCharacter }
	end

	local origin = worldPosition + Vector3.new(0, 6, 0)
	local result = workspace:Raycast(origin, Vector3.new(0, -maxDistance, 0), params)
	if result then
		return result.Position + result.Normal * 0.08
	end

	local down = workspace:Raycast(worldPosition, Vector3.new(0, -maxDistance, 0), params)
	if down then
		return down.Position + down.Normal * 0.08
	end

	return nil
end

return CombatHitbox
