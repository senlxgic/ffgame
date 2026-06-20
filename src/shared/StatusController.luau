--!strict
-- Client status chips (clone UI_Templates.Status, spring pop in/out).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared:WaitForChild("Spring"))

local Assets = ReplicatedStorage:WaitForChild("Assets")
local StatusTemplate = Assets:WaitForChild("UI_Templates"):WaitForChild("Status") :: Frame

local StatusController = {}

local originalSizes: { [GuiObject]: UDim2 } = {}
setmetatable(originalSizes, { __mode = "k" })

local function getOriginalSize(gui: GuiObject): UDim2
	local cached = originalSizes[gui]
	if cached then
		return cached
	end
	local size = gui.Size
	originalSizes[gui] = size
	return size
end

local function popIn(gui: GuiObject)
	local target = getOriginalSize(gui)
	gui.Visible = true
	gui.Size = UDim2.new(0, 0, 0, 0)
	Spring.target(gui, 0.2, 16, { Size = target })
end

local function popOut(gui: GuiObject, onDone: (() -> ())?)
	local target = UDim2.new(0, 0, 0, 0)
	local original = getOriginalSize(gui)
	if gui.Size ~= original and gui.Size.X.Offset == 0 and gui.Size.Y.Offset == 0 then
		gui.Size = original
	end

	Spring.target(gui, 0.22, 15, { Size = target })
	Spring.completed(gui, function()
		if gui.Parent then
			gui.Visible = false
			gui:Destroy()
		end
		if onDone then
			onDone()
		end
	end)
end

export type ShowOptions = {
	tickStep: number?,
	countdownFrom: number?,
}

-- Shows a timed status entry under StatusFrame (UIListLayout parent).
function StatusController.Show(parent: Frame, title: string, duration: number, opts: ShowOptions?): Frame?
	local tickStep = (opts and opts.tickStep) or 0.1
	local countdownFrom = (opts and opts.countdownFrom) or duration

	local frame = StatusTemplate:Clone()
	frame.Name = title:gsub("[^%w]", "")

	local titleLabel = frame:FindFirstChild("Title")
	local timerLabel = frame:FindFirstChild("Timer")
	if not titleLabel or not titleLabel:IsA("TextLabel") then
		frame:Destroy()
		warn("[StatusController] Status template missing Title TextLabel")
		return nil
	end
	if not timerLabel or not timerLabel:IsA("TextLabel") then
		frame:Destroy()
		warn("[StatusController] Status template missing Timer TextLabel")
		return nil
	end

	titleLabel.Text = title
	timerLabel.Text = string.format("%.1f", countdownFrom)

	frame.Parent = parent
	popIn(frame)

	local token = {}
	local active = true

	task.spawn(function()
		local remaining = countdownFrom
		while active and remaining > 0 do
			task.wait(tickStep)
			if not active then
				return
			end
			remaining = math.max(0, remaining - tickStep)
			timerLabel.Text = string.format("%.1f", remaining)
		end

		if not active then
			return
		end

		timerLabel.Text = "0.0"
		active = false
		popOut(frame)
	end)

	frame.Destroying:Connect(function()
		active = false
	end)

	return frame
end

return StatusController
