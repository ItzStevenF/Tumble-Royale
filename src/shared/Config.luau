--!strict
--[[
	Config
	======
	Every gameplay tuning number lives here, so designers (or Claude Code)
	can tweak the feel of the game without hunting through scripts.

	Units: studs, seconds, studs/second. Roblox default gravity is 196.2.
	Shared by server and client (lives in ReplicatedStorage.Shared).
]]

local Config = {}

--------------------------------------------------------------------------
-- World
--------------------------------------------------------------------------
Config.World = {
	-- Slightly lighter than Roblox default for a floatier, bouncier feel.
	Gravity = 170,
	-- Seconds before a fallen player respawns (lobby / test arena only;
	-- in matches, falling is handled by the round system).
	RespawnTime = 1.5,
	-- Build the Phase 1 movement test playground at server start.
	-- Turn this off once real maps exist (Phase 3+).
	BuildTestArena = true,
	-- Contestants physically bump into each other (lightly).
	PlayerCollisions = true,
	-- Parts below this Y are considered "fallen off the map".
	FallKillY = -60,
}

--------------------------------------------------------------------------
-- Movement (client side, the client owns its character physics)
--------------------------------------------------------------------------
Config.Movement = {
	-- Running: speed ramps from StartSpeed to MaxSpeed while input is held.
	-- This gives a feeling of momentum without making stops sluggish.
	StartSpeed = 15,
	MaxSpeed = 23,
	RampTime = 0.35, -- seconds to go from StartSpeed to MaxSpeed

	-- Jump height in studs (uses Humanoid.UseJumpPower = false).
	JumpHeight = 7.6,
	-- Short window after leaving a ledge where a jump still works.
	CoyoteTime = 0.12,
	-- A jump pressed slightly before landing is remembered this long.
	JumpBufferTime = 0.12,

	-- Dive: a committed forward lunge (Ctrl / E / gamepad X / touch DIVE).
	Dive = {
		ForwardSpeed = 40, -- horizontal launch speed
		UpSpeed = 22, -- vertical launch speed from the ground
		AirUpSpeed = 10, -- vertical boost when diving from mid-air
		AirSteer = 18, -- how much you can steer while diving (studs/s^2)
		PitchDegrees = 75, -- how far the body tilts forward
		Cooldown = 0.25, -- seconds after recovering before you can dive again
		OnePerAirtime = true, -- only one dive until you touch the ground
		SlideTime = 0.22, -- belly slide after landing a dive
		SlideFriction = 6, -- how fast the belly slide slows (higher = shorter)
		MaxDiveTime = 2.5, -- safety: auto-recover if somehow stuck diving
	},

	-- Stumble / knockback (hit by an obstacle or another player).
	Stumble = {
		MinTime = 0.45, -- minimum time knocked over
		MaxTime = 1.4, -- maximum time knocked over (big hits)
		-- Pressing jump while knocked over shortens the remaining time.
		MashReduce = 0.15,
		-- Impulses smaller than this (studs/s change) don't knock you over,
		-- they only push you.
		KnockOverThreshold = 28,
		-- Invulnerable to new knock-overs for this long after getting up,
		-- so players can't be chain-stunned forever.
		GraceTime = 0.6,
		MaxImpulse = 120, -- clamp for any single knockback velocity change
	},

	-- Getting back up after a dive or stumble.
	Recover = {
		Time = 0.22,
	},

	-- Big falls cause a brief stagger (not a full knock-over).
	HardLanding = {
		SpeedThreshold = 95, -- downward speed that counts as a hard landing
		SlowFactor = 0.55, -- speed multiplier during the stagger
		Time = 0.25,
	},
}

--------------------------------------------------------------------------
-- Special surfaces (tagged parts, see Tags.luau)
--------------------------------------------------------------------------
Config.Surfaces = {
	Slippery = {
		Friction = 0.02,
		FrictionWeight = 100,
	},
	Bouncy = {
		DefaultPower = 95, -- upward speed when touching a bounce pad
		Cooldown = 0.2,
	},
	Wind = {
		DefaultStrength = 14, -- drift speed (studs/s) added inside a wind zone
	},
	Conveyor = {
		DefaultSpeed = 12,
	},
	Spinner = {
		DefaultSpeed = 1.2, -- radians per second
		DefaultTorque = 1e9,
	},
	MovingPlatform = {
		DefaultTravel = 24, -- studs
		DefaultPeriod = 5, -- seconds for a full back-and-forth
	},
	Knockback = {
		DefaultForce = 60, -- velocity change applied on touch
		DefaultUp = 22,
		Cooldown = 0.5,
	},
}

--------------------------------------------------------------------------
-- Camera
--------------------------------------------------------------------------
Config.Camera = {
	BaseFov = 70,
	SpeedFovBonus = 8, -- extra FOV at max run speed
	DiveFovKick = 7, -- extra FOV burst when diving
	FovSpringSpeed = 10,
	StartZoom = 17, -- starting distance from the character
	MinZoom = 9,
	MaxZoom = 30,
	-- Look slightly above the character so obstacles ahead stay visible.
	HeightOffset = 1.6,
	Shake = {
		KnockbackAmount = 0.35,
		HardLandingAmount = 0.2,
		Decay = 7,
	},
}

--------------------------------------------------------------------------
-- Network / anti-exploit (server side)
--------------------------------------------------------------------------
Config.Validation = {
	-- Horizontal speeds above this, held for SustainTime, are logged.
	-- Phase 1 only logs; real enforcement comes in Phase 10.
	SuspiciousSpeed = 75,
	SustainTime = 1.0,
	CheckInterval = 0.25,
}

return Config
