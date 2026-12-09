--[[
	FootIK (client, R6)
	Procedural foot planting: on slopes, steps and uneven ground each leg slides up at the hip so its foot
	rests on the ground under it, and the body sinks a little so the lower foot can reach too.

	How it works, every frame (after animations are applied):
	  1. Raycast down under each leg to find the ground heights, and read the floor the body stands on.
	  2. Sink the body (Humanoid.HipHeight) so the LOWER foot touches its ground.
	  3. Lift the other leg at the hip (Motor6D.Transform) by the height difference.
	  4. Fade everything out while moving fast or in the air, and smooth it so it never pops.

	Usage (LocalScript):
		local FootIK = require(path.to.FootIK)
		local ik = FootIK.new(player.Character, MovementConfig.FootIK)
		ik:SetEnabled(false) -- e.g. while vaulting
]]

local RunService = game:GetService("RunService")

local FootIK = {}
FootIK.__index = FootIK

local LEG_LENGTH = 2 -- R6 leg height
local ROOT_ABOVE_FEET = 3 -- R6: root centre sits 3 studs above the floor at HipHeight 0
local GROUNDED = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
}

function FootIK.new(character: Model, config)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local torso = character:WaitForChild("Torso") :: BasePart

	local self = setmetatable({}, FootIK)
	self.Character = character
	self.Humanoid = humanoid
	self.Root = root
	self.Config = config
	self.Enabled = config.Enabled ~= false
	self.BaseHipHeight = humanoid.HipHeight

	self._legs = {
		Left = { Part = character:WaitForChild("Left Leg") :: BasePart, Joint = torso:WaitForChild("Left Hip") :: Motor6D },
		Right = { Part = character:WaitForChild("Right Leg") :: BasePart, Joint = torso:WaitForChild("Right Hip") :: Motor6D },
	}
	for _, leg in self._legs do
		leg.Lift = 0
		leg.Applied = nil
		leg.Base = nil
	end
	self._sink = 0

	self._params = RaycastParams.new()
	self._params.FilterType = Enum.RaycastFilterType.Exclude
	self._params.FilterDescendantsInstances = { character }

	-- Stepped runs after the Animator has written this frame's joint transforms
	self._connection = RunService.Stepped:Connect(function(_, dt)
		self:_step(dt)
	end)
	self._died = humanoid.Died:Connect(function()
		self:Destroy()
	end)
	return self
end

function FootIK:SetEnabled(enabled: boolean)
	self.Enabled = enabled
end

-- If another system changes the base hip height (a crouch, say), tell FootIK so it sinks from there.
function FootIK:SetBaseHipHeight(height: number)
	self.BaseHipHeight = height
end

function FootIK:_groundY(position: Vector3, reach: number): number?
	local origin = Vector3.new(position.X, self.Root.Position.Y, position.Z)
	local result = workspace:Raycast(origin, Vector3.new(0, -reach, 0), self._params)
	return result and result.Position.Y
end

-- How much of the effect to use right now (0 = off, 1 = full)
function FootIK:_weight(): number
	local cfg = self.Config
	if not self.Enabled or self.Humanoid.Health <= 0 or not GROUNDED[self.Humanoid:GetState()] then
		return 0
	end
	local v = self.Root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local fade = (speed - cfg.FullUntilSpeed) / math.max(cfg.FadeOutSpeed - cfg.FullUntilSpeed, 0.01)
	return 1 - math.clamp(fade, 0, 1)
end

-- Apply a lift on top of whatever the Animator wrote this frame (without stacking up when no animation
-- touches the joint).
local function applyLift(leg, lift: number)
	local joint = leg.Joint
	local base = joint.Transform
	if leg.Applied and base == leg.Applied then
		base = leg.Base -- nothing overwrote our last write: start again from the animation's value
	end
	local final = CFrame.new(0, lift, 0) * base
	joint.Transform = final
	leg.Applied = final
	leg.Base = base
end

function FootIK:_step(dt: number)
	local cfg = self.Config
	local weight = self:_weight()
	local root = self.Root
	local alpha = 1 - math.exp(-cfg.Smoothing * dt)

	local targetSink = 0
	local targets = { Left = 0, Right = 0 }

	if weight > 0 then
		local reach = root.Size.Y / 2 + LEG_LENGTH + cfg.MaxSink + 1
		-- the floor the humanoid is really standing on (a ray under the root can land on the
		-- wrong side of a step edge and leave both feet floating)
		local centre = root.Position.Y - ROOT_ABOVE_FEET - self.Humanoid.HipHeight
		local left = self:_groundY(self._legs.Left.Part.Position, reach)
		local right = self:_groundY(self._legs.Right.Part.Position, reach)
		if left and right then
			local lowest = math.min(left, right)
			targetSink = math.clamp(centre - lowest, 0, cfg.MaxSink)
			-- where a foot would stand with this sink, and how far each ground is above that
			local footY = centre - targetSink
			targets.Left = math.clamp(left - footY, 0, cfg.MaxLift)
			targets.Right = math.clamp(right - footY, 0, cfg.MaxLift)
		end
	end

	self._sink += (targetSink * weight - self._sink) * alpha
	self.Humanoid.HipHeight = self.BaseHipHeight - self._sink

	for side, leg in self._legs do
		leg.Lift += (targets[side] * weight - leg.Lift) * alpha
		if math.abs(leg.Lift) > 0.001 then
			applyLift(leg, leg.Lift)
		end
	end
end

function FootIK:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._died then
		self._died:Disconnect()
		self._died = nil
	end
	if self.Humanoid.Parent then
		self.Humanoid.HipHeight = self.BaseHipHeight
	end
end

return FootIK
