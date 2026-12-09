--[[
	MovementController (client)
	Sprint with stamina, crouch, slide and aim slowdown, driven by a config table.
	Movement animations are played through AnimationSlots, so they are ID-based.

	Usage (LocalScript):
		local MovementController = require(path.to.MovementController)
		local movement = MovementController.new(player.Character, MovementConfig)
		movement.StateChanged.Event:Connect(function(newState, oldState) end)
		movement:SetAiming(true)

	States: "Walk", "Sprint", "Crouch", "Slide"
]]

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AnimationSlots = require(script.Parent.AnimationSlots)

local MovementController = {}
MovementController.__index = MovementController

local ANIM_ITEM = "Movement"
local ANIM_VIEW = "Default"

function MovementController.new(character: Model, config)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local animator = humanoid:WaitForChild("Animator") :: Animator

	local self = setmetatable({}, MovementController)
	self.Character = character
	self.Humanoid = humanoid
	self.Root = root
	self.Config = config
	self.State = "Walk"
	self.Stamina = config.Stamina.Max
	self.Aiming = false
	self.Enabled = true

	self._speedMultipliers = {} -- [name] = multiplier (e.g. a hard landing slows you for a moment)
	self._sprintHeld = false
	self._crouchHeld = false
	self._crouchToggled = false
	self._lastStaminaUse = 0
	self._lastSlide = -math.huge
	self._slideEnds = 0
	self._slideVelocity = nil :: LinearVelocity?
	self._connections = {}

	self.StateChanged = Instance.new("BindableEvent")
	self.Anims = AnimationSlots.new(animator, { [ANIM_ITEM] = { [ANIM_VIEW] = config.Animations } })

	self:_bindInput()
	table.insert(self._connections, RunService.Heartbeat:Connect(function(dt)
		self:_update(dt)
	end))
	table.insert(self._connections, humanoid.Died:Connect(function()
		self:Destroy()
	end))

	self:_applyState("Walk")
	return self
end

function MovementController:SetAiming(aiming: boolean)
	self.Aiming = aiming
	if aiming and self.State == "Sprint" then
		self:_applyState("Walk")
	end
	self:_refreshSpeed()
end

function MovementController:GetStamina(): number
	return self.Stamina
end

-- Scale walk speed from another system without fighting over Humanoid.WalkSpeed.
-- Pass nil to remove it. Example: movement:SetSpeedMultiplier("HardLanding", 0.5)
function MovementController:SetSpeedMultiplier(name: string, multiplier: number?)
	self._speedMultipliers[name] = multiplier
	self:_refreshSpeed()
end

-- Turn input + state changes off (e.g. while vaulting). Turning it back on returns to Walk.
function MovementController:SetEnabled(enabled: boolean)
	self.Enabled = enabled
	if not enabled and self.State == "Slide" then
		self:_endSlide()
	end
	if enabled then
		self:_applyState("Walk")
	end
end

function MovementController:_bindInput()
	local keys = self.Config.Keys
	table.insert(self._connections, UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == keys.Sprint then
			self._sprintHeld = true
		elseif not self.Enabled then
			return
		elseif input.KeyCode == keys.Crouch then
			self._crouchHeld = true
			-- in the air the same key is the FallRoll roll key, so it shouldn't toggle a crouch
			if self.Humanoid:GetState() == Enum.HumanoidStateType.Freefall then
				return
			end
			if self.State == "Sprint" and self:_canSlide() then
				self:_startSlide()
			elseif self.Config.Crouch.Mode == "Toggle" then
				self._crouchToggled = not self._crouchToggled
			end
		end
	end))
	table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == keys.Sprint then
			self._sprintHeld = false
		elseif input.KeyCode == keys.Crouch then
			self._crouchHeld = false
		end
	end))
end

function MovementController:_wantsCrouch(): boolean
	if self.Config.Crouch.Mode == "Toggle" then
		return self._crouchToggled
	end
	return self._crouchHeld
end

function MovementController:_isMoving(): boolean
	return self.Humanoid.MoveDirection.Magnitude > 0.1
end

function MovementController:_canSlide(): boolean
	local slide = self.Config.Slide
	if not slide.Enabled then
		return false
	end
	if os.clock() - self._lastSlide < slide.Cooldown then
		return false
	end
	local horizontal = Vector3.new(self.Root.AssemblyLinearVelocity.X, 0, self.Root.AssemblyLinearVelocity.Z)
	return horizontal.Magnitude >= slide.MinSpeed
end

function MovementController:_startSlide()
	local slide = self.Config.Slide
	local direction = self.Humanoid.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = self.Root.CFrame.LookVector
	end
	direction = Vector3.new(direction.X, 0, direction.Z).Unit

	local attachment = self.Root:FindFirstChild("SlideAttachment") :: Attachment?
	if not attachment then
		attachment = Instance.new("Attachment")
		attachment.Name = "SlideAttachment"
		attachment.Parent = self.Root
	end

	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	velocity.MaxAxesForce = Vector3.new(1, 0, 1) * slide.MaxForce
	velocity.VectorVelocity = direction * slide.Speed
	velocity.Parent = self.Root

	self._slideVelocity = velocity
	self._slideDirection = direction
	self._slideStarted = os.clock()
	self._slideEnds = os.clock() + slide.Duration
	self._lastSlide = os.clock()
	self:_applyState("Slide")
end

function MovementController:_endSlide()
	if self._slideVelocity then
		self._slideVelocity:Destroy()
		self._slideVelocity = nil
	end
	-- Sliding counts as a crouch, so land in a crouch if the key is still held.
	if self.Config.Crouch.Mode == "Toggle" then
		self._crouchToggled = self._crouchHeld
	end
	self:_applyState(self:_wantsCrouch() and "Crouch" or "Walk")
end

function MovementController:_update(dt: number)
	local cfg = self.Config
	local stamina = cfg.Stamina
	if not self.Enabled then
		return
	end

	if self.State == "Slide" then
		local now = os.clock()
		if now >= self._slideEnds or self.Humanoid.FloorMaterial == Enum.Material.Air then
			self:_endSlide()
		elseif self._slideVelocity then
			-- Ease the slide speed down over its duration.
			local alpha = (now - self._slideStarted) / cfg.Slide.Duration
			local speed = cfg.Slide.Speed + (cfg.WalkSpeed - cfg.Slide.Speed) * alpha
			self._slideVelocity.VectorVelocity = self._slideDirection * speed
		end
		return
	end

	local wantsSprint = self._sprintHeld
		and not self.Aiming
		and not self:_wantsCrouch()
		and self:_isMoving()
		and (not stamina.Enabled or self.Stamina > 0)

	if wantsSprint and self.State ~= "Sprint" and stamina.Enabled and self.Stamina < stamina.MinToSprint then
		wantsSprint = false
	end

	local nextState = if wantsSprint then "Sprint" elseif self:_wantsCrouch() then "Crouch" else "Walk"
	if nextState ~= self.State then
		self:_applyState(nextState)
	end

	if stamina.Enabled then
		if self.State == "Sprint" then
			self.Stamina = math.max(0, self.Stamina - stamina.DrainPerSecond * dt)
			self._lastStaminaUse = os.clock()
		elseif os.clock() - self._lastStaminaUse >= stamina.RegenDelay then
			self.Stamina = math.min(stamina.Max, self.Stamina + stamina.RegenPerSecond * dt)
		end
	end
end

function MovementController:_refreshSpeed()
	local cfg = self.Config
	local speed = cfg.WalkSpeed
	if self.State == "Sprint" then
		speed = cfg.SprintSpeed
	elseif self.State == "Crouch" then
		speed = cfg.CrouchSpeed
	end
	if self.Aiming and self.State ~= "Slide" then
		speed = math.min(speed, cfg.AimSpeed)
	end
	for _, multiplier in self._speedMultipliers do
		speed *= multiplier
	end
	self.Humanoid.WalkSpeed = speed
end

function MovementController:_applyState(newState: string)
	local oldState = self.State
	self.State = newState

	self.Anims:StopItem(ANIM_ITEM, 0.15)
	if newState ~= "Walk" then
		self.Anims:Play(ANIM_ITEM, ANIM_VIEW, newState, 0.15)
	end

	local crouched = newState == "Crouch" or newState == "Slide"
	self.Humanoid.CameraOffset = if crouched then Vector3.new(0, self.Config.Crouch.CameraDrop, 0) else Vector3.zero

	self:_refreshSpeed()
	if oldState ~= newState then
		self.StateChanged:Fire(newState, oldState)
	end
end

function MovementController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._slideVelocity then
		self._slideVelocity:Destroy()
		self._slideVelocity = nil
	end
	self.Anims:Destroy()
	self.StateChanged:Destroy()
end

return MovementController
