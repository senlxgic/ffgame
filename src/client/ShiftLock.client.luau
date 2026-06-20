local Players = game:GetService("Players")

local ShiftLockController = require(script.Parent:WaitForChild("ShiftLockController"))

local player = Players.LocalPlayer
local controller = ShiftLockController.new(player)

player.AncestryChanged:Connect(function(_, parent)
	if not parent then
		controller:Destroy()
	end
end)
