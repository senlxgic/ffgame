-- Client-side stamina pool + StaminaBar UI (Spring-driven show/hide).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Spring = require(Shared:WaitForChild("Spring"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))

local HOLDER_VISIBLE_TRANSPARENCY = 0.55
local BAR_VISIBLE_TRANSPARENCY = 0
local HIDDEN_TRANSPARENCY = 1
local SLIDE_OFFSET_PX = 28

local StaminaController = {}
StaminaController.__index = StaminaController

local function cacheUDim2(gui: GuiObject, attrName: string): UDim2
	local attr = gui:GetAttribute(attrName)
	if typeof(attr) == "UDim2" then
		return attr
	end
	gui:SetAttribute(attrName, gui.Position)
	return gui.Position
end

local function springShow(gui: GuiObject, props: { [string]: any })
	Spring.target(
		gui,
		MovementConfig.STAMINA_UI_SHOW_DAMPING,
		MovementConfig.STAMINA_UI_SHOW_FREQ,
		props
	)
end

local function springHide(gui: GuiObject, props: { [string]: any })
	Spring.target(
		gui,
		MovementConfig.STAMINA_UI_HIDE_DAMPING,
		MovementConfig.STAMINA_UI_HIDE_FREQ,
		props
	)
end

function StaminaController.new(staminaBar: GuiObject, staminaHolder: GuiObject)
	local self = setmetatable({}, StaminaController)

	self._stamina = MovementConfig.STAMINA_MAX
	self._bar = staminaBar
	self._holder = staminaHolder

	self._barFullSize = staminaBar.Size
	staminaBar:SetAttribute("StaminaOriginalSize", self._barFullSize)

	self._holderRestPos = cacheUDim2(staminaHolder, "StaminaHolderRestPos")
	self._barRestPos = cacheUDim2(staminaBar, "StaminaBarRestPos")
	self._holderHiddenPos = self._holderRestPos + UDim2.new(0, 0, 0, SLIDE_OFFSET_PX)
	self._barHiddenPos = self._barRestPos + UDim2.new(0, 0, 0, SLIDE_OFFSET_PX)

	self._lastSpendTime = 0
	self._regenToken = 0
	self._uiToken = 0
	self._isRegenerating = false
	self._destroyed = false
	self._isVisible = false

	self._holder.Position = self._holderHiddenPos
	self._bar.Position = self._barHiddenPos
	if self._holder:IsA("GuiObject") then
		self._holder.BackgroundTransparency = HIDDEN_TRANSPARENCY
	end
	if self._bar:IsA("ImageLabel") or self._bar:IsA("ImageButton") then
		self._bar.ImageTransparency = HIDDEN_TRANSPARENCY
	else
		self._bar.BackgroundTransparency = HIDDEN_TRANSPARENCY
	end

	self:_applyBar(MovementConfig.STAMINA_MAX, true)

	return self
end

function StaminaController:Get(): number
	return self._stamina
end

function StaminaController:_applyBar(stamina: number, instant: boolean?)
	local ratio = math.clamp(stamina / MovementConfig.STAMINA_MAX, 0, 1)
	local full = self._barFullSize
	local targetSize = UDim2.new(
		full.X.Scale * ratio,
		math.round(full.X.Offset * ratio),
		full.Y.Scale,
		full.Y.Offset
	)

	if instant then
		Spring.stop(self._bar, "Size")
		self._bar.Size = targetSize
	else
		Spring.target(
			self._bar,
			MovementConfig.STAMINA_BAR_SIZE_DAMPING,
			MovementConfig.STAMINA_BAR_SIZE_FREQ,
			{ Size = targetSize }
		)
	end
end

function StaminaController:_setFadeVisible(visible: boolean)
	if self._destroyed or self._isVisible == visible then
		return
	end
	self._isVisible = visible

	if visible then
		springShow(self._holder, {
			Position = self._holderRestPos,
			BackgroundTransparency = HOLDER_VISIBLE_TRANSPARENCY,
		})
		springShow(self._bar, {
			Position = self._barRestPos,
		})
		if self._bar:IsA("ImageLabel") or self._bar:IsA("ImageButton") then
			springShow(self._bar, { ImageTransparency = BAR_VISIBLE_TRANSPARENCY })
		else
			springShow(self._bar, { BackgroundTransparency = BAR_VISIBLE_TRANSPARENCY })
		end
	else
		springHide(self._holder, {
			Position = self._holderHiddenPos,
			BackgroundTransparency = HIDDEN_TRANSPARENCY,
		})
		springHide(self._bar, {
			Position = self._barHiddenPos,
		})
		if self._bar:IsA("ImageLabel") or self._bar:IsA("ImageButton") then
			springHide(self._bar, { ImageTransparency = HIDDEN_TRANSPARENCY })
		else
			springHide(self._bar, { BackgroundTransparency = HIDDEN_TRANSPARENCY })
		end
	end
end

function StaminaController:_onSpend()
	self._lastSpendTime = os.clock()
	self._regenToken += 1
	self._isRegenerating = false
	self._uiToken += 1

	local uiToken = self._uiToken
	self:_setFadeVisible(true)

	task.delay(MovementConfig.STAMINA_BAR_HIDE_DELAY, function()
		if self._destroyed or uiToken ~= self._uiToken then
			return
		end
		if os.clock() - self._lastSpendTime < MovementConfig.STAMINA_BAR_HIDE_DELAY then
			return
		end
		if not self._isRegenerating then
			self:_setFadeVisible(false)
		end
	end)

	self:_startRegenLoop()
end

function StaminaController:_startRegenLoop()
	local regenToken = self._regenToken + 1
	self._regenToken = regenToken

	task.delay(MovementConfig.STAMINA_REGEN_DELAY, function()
		if self._destroyed or regenToken ~= self._regenToken then
			return
		end
		if self._stamina >= MovementConfig.STAMINA_MAX then
			return
		end

		self._isRegenerating = true
		local uiToken = self._uiToken + 1
		self._uiToken = uiToken

		task.delay(MovementConfig.STAMINA_BAR_REGEN_SHOW_DELAY, function()
			if self._destroyed or uiToken ~= self._uiToken or regenToken ~= self._regenToken then
				return
			end
			if self._isRegenerating and self._stamina < MovementConfig.STAMINA_MAX then
				self:_setFadeVisible(true)
			end
		end)

		while not self._destroyed and regenToken == self._regenToken and self._stamina < MovementConfig.STAMINA_MAX do
			local dt = task.wait()
			if regenToken ~= self._regenToken then
				break
			end
			if os.clock() - self._lastSpendTime < MovementConfig.STAMINA_REGEN_DELAY then
				break
			end

			self._stamina = math.min(
				MovementConfig.STAMINA_MAX,
				self._stamina + MovementConfig.STAMINA_REGEN_RATE * dt
			)
			self:_applyBar(self._stamina)

			if self._stamina >= MovementConfig.STAMINA_MAX then
				self._isRegenerating = false
				local hideToken = self._uiToken
				task.delay(MovementConfig.STAMINA_BAR_HIDE_DELAY, function()
					if self._destroyed or hideToken ~= self._uiToken then
						return
					end
					if not self._isRegenerating and os.clock() - self._lastSpendTime >= MovementConfig.STAMINA_REGEN_DELAY then
						self:_setFadeVisible(false)
					end
				end)
				break
			end
		end

		if regenToken == self._regenToken then
			self._isRegenerating = false
		end
	end)
end

function StaminaController:TrySpend(amount: number): boolean
	if amount <= 0 or self._stamina < amount then
		return false
	end

	self._stamina -= amount
	self:_applyBar(self._stamina)
	self:_onSpend()
	return true
end

function StaminaController:Destroy()
	self._destroyed = true
	self._regenToken += 1
	self._uiToken += 1
	Spring.stop(self._bar)
	Spring.stop(self._holder)
end

return StaminaController
