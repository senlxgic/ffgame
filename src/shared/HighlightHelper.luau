--[[
	
	
	 ██████╗ ██╗   ██╗██╗ ██████╗██╗  ██╗ ██████╗  █████╗ ███╗   ███╗███████╗
██╔═══██╗██║   ██║██║██╔════╝██║ ██╔╝██╔════╝ ██╔══██╗████╗ ████║██╔════╝
██║   ██║██║   ██║██║██║     █████╔╝ ██║  ███╗███████║██╔████╔██║█████╗  
██║▄▄ ██║██║   ██║██║██║     ██╔═██╗ ██║   ██║██╔══██║██║╚██╔╝██║██╔══╝  
╚██████╔╝╚██████╔╝██║╚██████╗██║  ██╗╚██████╔╝██║  ██║██║ ╚═╝ ██║███████╗
 ╚══▀▀═╝  ╚═════╝ ╚═╝ ╚═════╝╚═╝  ╚═╝ ╚═════╝ ╚═╝  ╚═╝╚═╝     ╚═╝╚══════╝
                                                                         

	Made by lxgic, under his project QuickGame

	Module for handling skill highlights on characters.	

	
	BASIC USAGE: 
	+ Use .AddHighlight for a basic white highlight with a specified outline color (parameter)
	+ Use .DamageHighlight for a damage indicating highlight (red colored) with custom outline color (parameter)
	
	
	USAGE EXAMPLES:
		HighlightHelper.AddHighlight(character, Color3.fromRGB(255, 255, 255))
		HighlightHelper.DamageHighlight(character, Color3.fromRGB(255, 0, 0))
	
	!! USE ONLY ON CLIENT AND ENSURE THE CLEANUP TAKES PLACE (ALREADY CODED) !!
	
	
]]

local HighlightHelper = {}

local TweenService = game:GetService("TweenService")


function HighlightHelper.AddHighlight(character: Model, outlineColor: Color3, fillColor: Color3?): Highlight
	fillColor = fillColor or Color3.new(1, 1, 1)

	local existingHighlight = character:FindFirstChild("SkillHighlight")
	if existingHighlight then
		existingHighlight:Destroy()
	end


	local highlight = Instance.new("Highlight")
	highlight.Name = "SkillHighlight"
	highlight.OutlineColor = outlineColor
	highlight.OutlineTransparency = 0.6
	highlight.FillColor = fillColor
	highlight.FillTransparency = 0.6
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = character

	
	local fadeOutTween = TweenService:Create(
		highlight,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			OutlineTransparency = 1,
			FillTransparency = 1
		}
	)

	fadeOutTween:Play()

	fadeOutTween.Completed:Connect(function()
		if highlight.Parent then
			highlight:Destroy()
		end
	end)

	return highlight
end

function HighlightHelper.DamageHighlight(character: Model, outlineColor: Color3): Highlight

	local existingHighlight = character:FindFirstChild("SkillHighlight")
	if existingHighlight then
		existingHighlight:Destroy()
	end


	local highlight = Instance.new("Highlight")
	highlight.Name = "SkillHighlight"
	highlight.OutlineColor = outlineColor
	highlight.OutlineTransparency = 0.1
	highlight.FillColor = Color3.new(1, 0, 0.0156863) -- White
	highlight.FillTransparency = 0.6
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = character


	local fadeOutTween = TweenService:Create(
		highlight,
		TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			OutlineTransparency = 1,
			FillTransparency = 1
		}
	)

	fadeOutTween:Play()

	fadeOutTween.Completed:Connect(function()
		if highlight.Parent then
			highlight:Destroy()
		end
	end)

	return highlight
end


return HighlightHelper

