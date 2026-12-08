--[[
	EdgeBalance (client, R6)
	Standing still with one foot over nothing (no ground within Gap studs under it) for a grace period
	starts a balance wobble. Get both feet back on the ground within Time seconds, or you're shoved off
	toward the side with no ground.

	Usage (LocalScript):
		local EdgeBalance = require(path.to.EdgeBalance)
		local balance = EdgeBalance.new(player.Character, MovementConfig.EdgeBalance)
		balance.Started.Event:Connect(function(side, seconds) end)  -- show a "step back!" bar, say
		balance.Recovered.Event:Connect(function() end)
		balance.Shoved.Event:Connect(function(side) end)
		print(balance:GetProgress()) -- 0..1 while wobbling, nil otherwise

	Animation slot: config.Animations.Wobble (played on your own Animator, so everyone sees it).
]]

local RunService = game:GetService("RunService")

local AnimationSlots = require(script.Parent.AnimationSlots)

local EdgeBalance = {}
EdgeBalance.__index = EdgeBalance

local GROUNDED = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
}

function EdgeBalance.new(character: Model, config)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:WaitForChild("Animator") :: Animator

	local self = setmetatable({}, EdgeBalance)
	self.Character = character
	self.Humanoid = humanoid
	self.Root = character:WaitForChild("HumanoidRootPart") :: BasePart
	self.Config = config
	self.Enabled = config.Enabled ~= false

	self._legs = { Left = character:WaitForChild("Left Leg") :: BasePart, Right = character:WaitForChild("Right Leg") :: BasePart }
	self._edgeSince = nil
	self._wobbleStart = nil
	self._wobbleSide = nil
	self._lastWobble = -math.huge

	self.Started = Instance.new("BindableEvent")
	self.Recovered = Instance.new("BindableEvent")
	self.Shoved = Instance.new("BindableEvent")
	self.Anims = AnimationSlots.new(animator, { Balance = { Default = config.Animations } })

	self._params = RaycastParams.new()
	self._params.FilterType = Enum.RaycastFilterType.Exclude
	self._params.FilterDescendantsInstances = { character }

	self._connection = RunService.Heartbeat:Connect(function()
		self:_step()
	end)
	self._died = humanoid.Died:Connect(function()
		self:Destroy()
	end)
	return self
end

function EdgeBalance:SetEnabled(enabled: boolean)
	self.Enabled = enabled
	if not enabled then
		self:_stopWobble(false)
		self._edgeSince = nil
	end
end

-- 0..1 through the wobble (1 = about to be shoved), or nil when not wobbling
function EdgeBalance:GetProgress(): number?
	if not self._wobbleStart then
		return nil
	end
	return math.clamp((os.clock() - self._wobbleStart) / self.Config.Time, 0, 1)
end

-- Is there ground within Gap studs below where this foot stands?
function EdgeBalance:_supported(leg: BasePart): boolean
	local root = self.Root
	local footY = leg.Position.Y - leg.Size.Y / 2
	local origin = Vector3.new(leg.Position.X, root.Position.Y, leg.Position.Z)
	local depth = (root.Position.Y - footY) + self.Config.Gap
	return workspace:Raycast(origin, Vector3.new(0, -depth, 0), self._params) ~= nil
end

function EdgeBalance:_stopWobble(recovered: boolean)
	if not self._wobbleStart then
		return
	end
	self._wobbleStart = nil
	self._wobbleSide = nil
	self._lastWobble = os.clock()
	local track = self.Anims:Get("Balance", "Default", "Wobble")
	if track then
		track:Stop(self.Config.FadeTime)
	end
	if recovered then
		self.Recovered:Fire()
	end
end

function EdgeBalance:_shove(side: string)
	local cfg = self.Config
	local root = self.Root
	local leg = self._legs[side]
	-- push toward the hanging foot's side, flat
	local away = leg.Position - root.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.05 then
		away = root.CFrame.RightVector * (side == "Right" and 1 or -1)
	end
	away = away.Unit

	local attachment = Instance.new("Attachment")
	attachment.Name = "EdgeShoveAttachment"
	attachment.Parent = root
	local push = Instance.new("LinearVelocity")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	push.MaxAxesForce = Vector3.new(1, 0, 1) * cfg.ShoveForce
	push.VectorVelocity = away * cfg.ShoveSpeed
	push.Parent = root
	task.delay(cfg.ShoveTime, function()
		push:Destroy()
		attachment:Destroy()
	end)

	self:_stopWobble(false)
	self.Shoved:Fire(side)
end

function EdgeBalance:_step()
	local cfg = self.Config
	local humanoid = self.Humanoid
	if not self.Enabled or humanoid.Health <= 0 or not GROUNDED[humanoid:GetState()] then
		self._edgeSince = nil
		self:_stopWobble(false)
		return
	end

	local left = self:_supported(self._legs.Left)
	local right = self:_supported(self._legs.Right)
	local hanging = if left and not right then "Right" elseif right and not left then "Left" else nil
	local now = os.clock()

	if self._wobbleStart then
		if not hanging then
			self:_stopWobble(left and right) -- both feet down = recovered
		elseif now - self._wobbleStart >= cfg.Time then
			self:_shove(self._wobbleSide)
		end
		return
	end

	local v = self.Root.AssemblyLinearVelocity
	local slowEnough = Vector3.new(v.X, 0, v.Z).Magnitude <= cfg.MaxSpeed
	if not hanging or not slowEnough then
		self._edgeSince = nil
		return
	end

	-- grace period: the foot has to hang over the edge StartDelay seconds straight
	self._edgeSince = self._edgeSince or now
	if now - self._edgeSince >= cfg.StartDelay and now - self._lastWobble >= cfg.Cooldown then
		self._edgeSince = nil
		self._wobbleStart = now
		self._wobbleSide = hanging
		self.Anims:Play("Balance", "Default", "Wobble", cfg.FadeTime)
		self.Started:Fire(hanging, cfg.Time)
	end
end

function EdgeBalance:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._died then
		self._died:Disconnect()
		self._died = nil
	end
	self.Anims:Destroy()
	self.Started:Destroy()
	self.Recovered:Destroy()
	self.Shoved:Destroy()
end

return EdgeBalance
