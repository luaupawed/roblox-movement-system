-- Example movement config (put it in ReplicatedStorage). Replace the zeros with your own animation IDs.
return {
	---------------------------------------------------------------- MovementController
	WalkSpeed = 16,
	SprintSpeed = 24,
	CrouchSpeed = 8,
	AimSpeed = 10, -- speed cap while aiming (your aim code calls movement:SetAiming(true))

	Keys = {
		Sprint = Enum.KeyCode.LeftShift,
		Crouch = Enum.KeyCode.C, -- press while sprinting to slide
	},

	Stamina = {
		Enabled = true,
		Max = 100,
		DrainPerSecond = 20,
		RegenPerSecond = 15,
		RegenDelay = 1, -- seconds after sprinting before stamina refills
		MinToSprint = 15, -- need at least this much to start sprinting
	},

	Crouch = {
		Mode = "Toggle", -- "Toggle" or "Hold"
		CameraDrop = -1.5, -- camera offset while crouched or sliding
	},

	Slide = {
		Enabled = true,
		Speed = 34, -- starting slide speed, eases down to WalkSpeed
		Duration = 0.6,
		Cooldown = 1.2,
		MinSpeed = 18, -- must be moving at least this fast to slide
		MaxForce = 20000,
	},

	Animations = { Sprint = 0, Crouch = 0, Slide = 0 }, -- Walk uses the default Roblox walk

	---------------------------------------------------------------- FootIK (R6)
	FootIK = {
		Enabled = true,
		MaxSink = 1.2, -- most the body may sink so the lower foot reaches (studs)
		MaxLift = 2.0, -- most a leg may slide up at the hip (studs)
		FullUntilSpeed = 2, -- full effect while slower than this (studs/s)
		FadeOutSpeed = 12, -- fully off at this speed and faster
		Smoothing = 12, -- higher = settles faster
	},

	---------------------------------------------------------------- EdgeBalance (R6)
	EdgeBalance = {
		Enabled = true,
		Gap = 1.0, -- studs of empty space under a foot that count as "over the edge"
		StartDelay = 2.0, -- the foot must hang over the edge this long before the wobble starts
		MaxSpeed = 2, -- only starts while moving slower than this (studs/s)
		Time = 2.5, -- seconds to get both feet back down once the wobble starts
		ShoveSpeed = 14, -- sideways push off the edge (studs/s)
		ShoveTime = 0.3, -- seconds the push lasts
		ShoveForce = 30000,
		Cooldown = 1.0, -- seconds after a wobble before another can start
		FadeTime = 0.15, -- wobble animation fade in / out
		Animations = { Wobble = 0 },
	},

	---------------------------------------------------------------- Vaulting (R6)
	Vaulting = {
		Enabled = true,
		Key = Enum.KeyCode.Space, -- jump in front of an obstacle = vault
		MinHeight = 1.5, -- lower than this: just step / jump over it
		MaxHeight = 4.5, -- higher than this: can't vault it
		Reach = 3, -- how far in front an obstacle can be
		MaxDepth = 4, -- obstacles deeper than this (a table, a crate) can't be vaulted
		Clearance = 1.5, -- room needed above the top (studs)
		LandDistance = 2, -- how far past the far side you land
		MaxDrop = 6, -- how far below the top the landing may be
		Duration = 0.45, -- seconds for the whole vault
		Animations = { Vault = 0 },
	},

	---------------------------------------------------------------- FallRoll
	FallRoll = {
		Enabled = true,
		RollSpeed = 55, -- falling faster than this (studs/s) can roll
		RollNeedsKey = true, -- press RollKey within RollWindow before landing to roll (false: big falls always roll and HardSpeed never happens)
		RollKey = Enum.KeyCode.C,
		RollWindow = 0.4,
		RollPush = 22, -- forward speed during the roll
		RollTime = 0.35,
		RollForce = 25000,
		HardSpeed = 75, -- falling faster than this without rolling = hard landing
		HardSlowMultiplier = 0.5, -- walk speed while recovering
		HardSlowTime = 1.0,
		Animations = { Roll = 0, HardLanding = 0 },
	},
}
