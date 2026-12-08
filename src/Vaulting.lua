--[[
	Vaulting (client, R6)
	Press jump in front of an obstacle between MinHeight and MaxHeight studs tall (and no deeper than
	MaxDepth) to vault over it instead of jumping.

	How it finds a vault:
	  1. A ray forward at knee height must hit something within Reach.
	  2. A ray down from above that spot finds the obstacle's top; its height must be in range.
	  3. A ray forward just over the top must be clear (room for your body).
	  4. A ray down past the far side must find ground to land on.
	Then it carries you up, over and down along three waypoints with a LinearVelocity, and plays the
	Vault animation slot.

	Usage (LocalScript):
		local Vaulting = require(path.to.Vaulting)
		local vault = Vaulting.new(player.Character, MovementConfig.Vaulting)
		vault.Started.Event:Connect(function(height) end)
		vault.Finished.Event:Connect(function() end)
]]

local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")

local AnimationSlots = require(script.Parent.AnimationSlots)

local Vaulting = {}
Vaulting.__index = Vaulting

local ACTION = "MovementSystemVault"
local ROOT_ABOVE_FEET = 3 -- R6: root centre is 3 studs above the feet
local GROUNDED = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
}

function Vaulting.new(character: Model, config)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:WaitForChild("Animator") :: Animator

	local self = setmetatable({}, Vaulting)
	self.Character = character
	self.Humanoid = humanoid
	self.Root = character:WaitForChild("HumanoidRootPart") :: BasePart
	self.Config = config
	self.Enabled = config.Enabled ~= false
	self.Vaulting = false

	self.Started = Instance.new("BindableEvent")
	self.Finished = Instance.new("BindableEvent")
	self.Anims = AnimationSlots.new(animator, { Vault = { Default = config.Animations } })

	self._params = RaycastParams.new()
	self._params.FilterType = Enum.RaycastFilterType.Exclude
	self._params.FilterDescendantsInstances = { character }

	-- Bound above the default jump so a vault replaces the jump; anything else passes through.
	ContextActionService:BindActionAtPriority(ACTION, function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if self:TryVault() then
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, config.Key or Enum.KeyCode.Space)

	self._died = humanoid.Died:Connect(function()
		self:Destroy()
	end)
	return self
end

function Vaulting:SetEnabled(enabled: boolean)
	self.Enabled = enabled
end

function Vaulting:_cast(origin: Vector3, direction: Vector3)
	return workspace:Raycast(origin, direction, self._params)
end

-- Returns { Height, Up, Over, Land } waypoints for the root, or nil when there's nothing to vault.
function Vaulting:Find()
	local cfg = self.Config
	local root = self.Root
	local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local feetY = root.Position.Y - ROOT_ABOVE_FEET - self.Humanoid.HipHeight

	-- 1. something in front at knee height
	local kneeOrigin = Vector3.new(root.Position.X, feetY + 1, root.Position.Z)
	local front = self:_cast(kneeOrigin, forward * cfg.Reach)
	if not front then
		return nil
	end

	-- 2. its top
	local probe = front.Position + forward * 0.3
	local topHit = self:_cast(Vector3.new(probe.X, feetY + cfg.MaxHeight + 1, probe.Z), Vector3.new(0, -(cfg.MaxHeight + 1), 0))
	if not topHit then
		return nil
	end
	local height = topHit.Position.Y - feetY
	if height < cfg.MinHeight or height > cfg.MaxHeight then
		return nil
	end

	-- 3. room for the body just over the top
	local clearY = topHit.Position.Y + cfg.Clearance
	local overStart = Vector3.new(root.Position.X, clearY, root.Position.Z)
	if self:_cast(overStart, forward * ((front.Position - kneeOrigin).Magnitude + cfg.MaxDepth + 1)) then
		return nil
	end

	-- 4. the far side: the obstacle must end within MaxDepth, with ground to land on
	local landProbe = front.Position + forward * (cfg.MaxDepth + cfg.LandDistance)
	local beyondTop = self:_cast(Vector3.new(landProbe.X, topHit.Position.Y + 0.5, landProbe.Z), Vector3.new(0, -0.6, 0))
	if beyondTop then
		return nil -- still on top of it: too deep to vault
	end
	local land = self:_cast(Vector3.new(landProbe.X, topHit.Position.Y + 0.5, landProbe.Z), Vector3.new(0, -(cfg.MaxDrop + height), 0))
	if not land then
		return nil
	end

	local rootY = clearY + ROOT_ABOVE_FEET - 1
	return {
		Height = height,
		Up = Vector3.new(front.Position.X, rootY, front.Position.Z) - forward * 0.5,
		Over = Vector3.new(landProbe.X, rootY, landProbe.Z) - forward * cfg.LandDistance * 0.5,
		Land = land.Position + Vector3.new(0, ROOT_ABOVE_FEET, 0),
	}
end

function Vaulting:TryVault(): boolean
	if not self.Enabled or self.Vaulting or self.Humanoid.Health <= 0 or not GROUNDED[self.Humanoid:GetState()] then
		return false
	end
	local path = self:Find()
	if not path then
		return false
	end
	task.spawn(function()
		self:_run(path)
	end)
	return true
end

function Vaulting:_run(path)
	local cfg = self.Config
	local root = self.Root
	local humanoid = self.Humanoid
	self.Vaulting = true
	self.Started:Fire(path.Height)
	self.Anims:Play("Vault", "Default", "Vault", 0.05)

	local autoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false

	local attachment = Instance.new("Attachment")
	attachment.Name = "VaultAttachment"
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.MaxForce = math.huge
	mover.Parent = root

	-- three legs of the trip, by share of Duration
	local legs = {
		{ Target = path.Up, Time = cfg.Duration * 0.35 },
		{ Target = path.Over, Time = cfg.Duration * 0.35 },
		{ Target = path.Land, Time = cfg.Duration * 0.30 },
	}
	for _, leg in legs do
		local finish = os.clock() + leg.Time
		while os.clock() < finish and humanoid.Health > 0 do
			local remaining = math.max(finish - os.clock(), 1 / 60)
			mover.VectorVelocity = (leg.Target - root.Position) / remaining
			RunService.Heartbeat:Wait()
		end
	end

	mover:Destroy()
	attachment:Destroy()
	humanoid.AutoRotate = autoRotate
	self.Vaulting = false
	self.Finished:Fire()
end

function Vaulting:Destroy()
	ContextActionService:UnbindAction(ACTION)
	if self._died then
		self._died:Disconnect()
		self._died = nil
	end
	self.Anims:Destroy()
	self.Started:Destroy()
	self.Finished:Destroy()
end

return Vaulting
