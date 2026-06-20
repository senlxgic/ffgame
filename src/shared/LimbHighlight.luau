local TweenService = game:GetService("TweenService")

local LimbHighlight = {}

function LimbHighlight.Flash(limb: BasePart?, color: Color3?, duration: number?)
	if not limb then
		return
	end
	duration = duration or 0.35
	color = color or Color3.fromRGB(255, 255, 255)

	local existing = limb:FindFirstChild("LimbCombatHighlight")
	if existing then
		existing:Destroy()
	end

	local character = limb:FindFirstAncestorOfClass("Model")
	local highlight = Instance.new("Highlight")
	highlight.Name = "LimbCombatHighlight"
	highlight.Adornee = limb
	highlight.FillColor = color
	highlight.OutlineColor = color
	highlight.FillTransparency = 0.45
	highlight.OutlineTransparency = 0.25
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = character or limb

	TweenService:Create(highlight, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()

	task.delay(duration, function()
		if highlight.Parent then
			highlight:Destroy()
		end
	end)
end

return LimbHighlight
