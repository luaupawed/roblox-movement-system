--[[
	FallRoll (client)
	Reacts to how hard you land:
	  - falling faster than RollSpeed: a forward roll (Roll animation slot + a short push forward).
	    If RollNeedsKey is on, you have to press the roll key within RollWindow seconds before landing.
	  - falling faster than HardSpeed without a roll: a hard landing (HardLanding slot) that slows you
	    for a moment.
	Fires Landed(fallSpeed, kind) for every landing, kind = "Roll", "Hard" or "Soft", so a server script
	can add fall damage if you want it (validate it there, not here).

	Usage (LocalScript):
		local FallRoll = require(path.to.FallRoll)
		local roll = FallRoll.new(player.Character, MovementConfig.FallRoll, movement) -- movement is optional
		roll.Landed.Event:Connect(function(speed, kind) end)
]]

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AnimationSlots = require(script.Parent.AnimationSlots)

local FallRoll = {}
FallRoll.__index = FallRoll

-- movement: an optional MovementController, so the hard-landing slowdown uses its speed multipliers
function FallRoll.new(character: Model, config, movement)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:WaitForChild("Animator") :: Animator

	local self = setmetatable({}, FallRoll)
	self.Character = character
	self.Humanoid = humanoid
	self.Root = character:WaitForChild("HumanoidRootPart") :: BasePart
	self.Config = config
	self.Movement = movement
	self.Enabled = config.Enabled ~= false

	self._peakFallSpeed = 0
	self._rollPressedAt = -math.huge
	self._connections = {}

	self.Landed = Instance.new("BindableEvent")
	self.Anims = AnimationSlots.new(animator, { Landing = { Default = config.Animations } })

	-- track the fastest downward speed while in the air
	table.insert(self._connections, RunService.Heartbeat:Connect(function()
		if humanoid:GetState() == Enum.HumanoidStateType.Freefall then
			local down = -self.Root.AssemblyLinearVelocity.Y
			if down > self._peakFallSpeed then
				self._peakFallSpeed = down
			end
		end
	end))
	table.insert(self._connections, humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed then
			local speed = self._peakFallSpeed
			self._peakFallSpeed = 0
			self:_land(speed)
		elseif new == Enum.HumanoidStateType.Freefall then
			self._peakFallSpeed = 0
		end
	end))
	table.insert(self._connections, UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == config.RollKey then
			self._rollPressedAt = os.clock()
		end
	end))
	table.insert(self._connections, humanoid.Died:Connect(function()
		self:Destroy()
	end))
	return self
end

function FallRoll:SetEnabled(enabled: boolean)
	self.Enabled = enabled
end

function FallRoll:_land(speed: number)
	local cfg = self.Config
	if not self.Enabled or self.Humanoid.Health <= 0 then
		return
	end
	local keyOk = not cfg.RollNeedsKey or (os.clock() - self._rollPressedAt) <= cfg.RollWindow

	if speed >= cfg.RollSpeed and keyOk then
		self:_roll()
		self.Landed:Fire(speed, "Roll")
	elseif speed >= cfg.HardSpeed then
		self:_hardLanding()
		self.Landed:Fire(speed, "Hard")
	else
		self.Landed:Fire(speed, "Soft")
	end
end

function FallRoll:_roll()
	local cfg = self.Config
	local root = self.Root
	self.Anims:Play("Landing", "Default", "Roll", 0.05)

	local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local attachment = Instance.new("Attachment")
	attachment.Name = "RollAttachment"
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	push.MaxAxesForce = Vector3.new(1, 0, 1) * cfg.RollForce
	push.VectorVelocity = forward * cfg.RollPush
	push.Parent = root
	task.delay(cfg.RollTime, function()
		push:Destroy()
		attachment:Destroy()
	end)
end

function FallRoll:_hardLanding()
	local cfg = self.Config
	self.Anims:Play("Landing", "Default", "HardLanding", 0.05)
	if self.Movement then
		self.Movement:SetSpeedMultiplier("HardLanding", cfg.HardSlowMultiplier)
	else
		self._savedSpeed = self._savedSpeed or self.Humanoid.WalkSpeed
		self.Humanoid.WalkSpeed = self._savedSpeed * cfg.HardSlowMultiplier
	end
	task.delay(cfg.HardSlowTime, function()
		if self.Movement then
			self.Movement:SetSpeedMultiplier("HardLanding", nil)
		elseif self._savedSpeed and self.Humanoid.Parent then
			self.Humanoid.WalkSpeed = self._savedSpeed
			self._savedSpeed = nil
		end
	end)
end

function FallRoll:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self.Anims:Destroy()
	self.Landed:Destroy()
end

return FallRoll
