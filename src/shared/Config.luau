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
	-- Build the Phase 1 movement test playground at server start. The
	-- lobby's practice pad leads to it. Turn off for release builds.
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
	Sticky = {
		DefaultSpeedFactor = 0.45, -- run speed multiplier on a Sticky floor
	},
	LowGravity = {
		-- Fraction of normal gravity inside a LowGravity zone. At 0.55 a
		-- running jump goes about 25 studs and 14 high (normal: 14 and 7.6).
		DefaultGravity = 0.55,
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
	Swinger = {
		DefaultAmplitude = 60, -- degrees either side of hanging straight down
		DefaultPeriod = 3, -- seconds for a full swing there and back
		Torque = 1e9,
	},
	Tilter = {
		DefaultAmplitude = 14, -- degrees either side of level
		DefaultPeriod = 4,
		Torque = 1e9,
	},
	Crumble = {
		DefaultDelay = 0.55, -- seconds a tile shakes before it drops
		DefaultRespawn = 0, -- 0 = gone for the rest of the round
		CheckInterval = 0.1, -- how often the server looks under each player
	},
	BreakableDoor = {
		BurstSpeed = 40, -- how fast a burst door flies away
		FadeTime = 1.2,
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
	-- Server-side movement checks (Services/MovementValidator, maths in
	-- Shared/MovementCheck). Horizontal speeds only.
	SuspiciousSpeed = 75, -- studs/s held for SustainTime = "speeding"
	SustainTime = 1.0,
	TeleportSpeed = 190, -- studs/s in one sample = "teleport"...
	MinTeleportDistance = 20, -- ...but only if it also moved this far
	GraceTime = 1.5, -- after a server move (respawn, round start, pads)...
	GraceRadius = 30, -- ...the character must turn up within this of the target
	StrikeDecay = 20, -- seconds for one strike to fade
	CheckInterval = 0.25,
	-- Enforce = true puts a cheating character back at its last good spot.
	-- false only logs (use while tuning the numbers above in Studio).
	Enforce = true,
	-- Kick after this many strikes at once. 0 = never kick (default until
	-- the limits are proven in real play: lag can cause a rare strike).
	KickStrikes = 0,
	KickMessage = "Tumble Royale: unusual movement detected. Please rejoin.",
}

--------------------------------------------------------------------------
-- Places in the world (server builds these)
--------------------------------------------------------------------------
Config.Places = {
	-- Centre of the lobby floor. Players spawn here between matches.
	LobbyCenter = Vector3.new(0, 0, -240),
	-- Match maps are built here, away from the lobby and test arena.
	ArenaOrigin = Vector3.new(800, 0, 0),
	-- Where the lobby's practice pad sends you (start of the test arena).
	PracticeStart = Vector3.new(0, 3, 0),
}

--------------------------------------------------------------------------
-- Match flow (server side). Phase 2.
--------------------------------------------------------------------------
Config.Match = {
	MinPlayers = 2, -- players needed to start a match in a live server
	-- In Studio one player is enough, so the whole loop can be tested alone.
	StudioMinPlayers = 1,
	MaxContestants = 24, -- extra players wait for the next match
	-- Rounds a solo Studio test plays (the last one counts as the final).
	SoloRounds = 2,
	-- Share of players that qualify each round, in order. The owner's
	-- plan for 24 players is 24 -> 16 -> 10 -> 5 -> 1 (final).
	QualifyRatios = { 16 / 24, 10 / 16, 5 / 10 },
	-- Seconds for each phase.
	IntermissionTime = 20, -- lobby countdown once enough players are in
	FullLobbyIntermission = 6, -- shorter countdown when the lobby is full
	IntroTime = 5, -- map name + rules
	CountdownTime = 3, -- 3, 2, 1, GO
	ResultsTime = 6, -- who qualified
	ChampionTime = 9, -- winner celebration before returning to the lobby
	DefaultRoundTime = 150, -- a map can set its own timeLimit
	-- A map is not picked again until this many other maps have been played
	-- (when there are enough maps).
	RecentMapMemory = 3,
	-- A final must end with one winner. If several survive a final (e.g. a
	-- survival final that times out), they play the final again, up to this
	-- many extra times; after that the first listed survivor wins.
	MaxExtraFinals = 2,
	-- Players must press PLAY (Ready attribute) to be picked for a match.
	-- Set false to put everyone in the lobby into every match.
	RequireReady = true,
	-- Seconds between SetReady requests from one player.
	ReadyCooldown = 0.5,
}

-- Cosmetics on characters (Services/AppearanceService).
Config.Appearance = {
	-- Remove Roblox avatar accessories and clothing so everyone is a
	-- Tumble Royale runner in their chosen colours and hat.
	UniformLook = true,
}

-- Saved player data (Services/DataService). Changing StoreName starts
-- everyone fresh, so only do it on purpose.
Config.Data = {
	StoreName = "TumbleRoyale_PlayerData_v1",
	CrownsBoard = "TumbleRoyale_Crowns_v1", -- OrderedDataStore for the leaderboard
	LoadRetries = 5,
	SaveRetries = 3,
	RetryDelay = 2, -- seconds, multiplied by the attempt number
	AutosaveInterval = 120,
	LockTimeout = 600, -- seconds before another server's lock counts as stale
	ProfilePushInterval = 0.5, -- at most this often per player
	LeaderboardRefresh = 120,
	LeaderboardSize = 10,
	RequestCooldown = 0.25, -- shop / equip / claim requests per player
}

--------------------------------------------------------------------------
-- AI contestants (Phase 8). Bots fill empty spots so a match can start
-- with just a few real players. See server/Services/BotService.luau.
--------------------------------------------------------------------------
Config.Bots = {
	Enabled = true,
	-- Bots top the match up to this many contestants (never above
	-- Config.Match.MaxContestants). 0 = never add bots.
	FillTo = 16,
	-- Real players (who pressed PLAY) needed before bots fill the rest.
	MinHumans = 1,
	-- 0..1: how good the field is on average (each bot varies around it).
	AverageSkill = 0.55,
	-- Chance each cosmetic slot gets a random shop item instead of the default.
	CosmeticChance = 0.7,
	ThinkInterval = 0.1, -- seconds between decisions
	StunTime = 0.9, -- seconds a bot stays down after a big knock
	RespawnDelay = 1.5,
	-- Roblox's standard R15 animations (not custom art; swap in your own).
	Animations = {
		Idle = "rbxassetid://507766388",
		Walk = "rbxassetid://507777826",
		Run = "rbxassetid://507767714",
		Jump = "rbxassetid://507765000",
		Fall = "rbxassetid://507767968",
	},
}

--------------------------------------------------------------------------
-- Matchmaking (Phase 8)
--------------------------------------------------------------------------
Config.Matchmaking = {
	-- Private (VIP) servers: the owner can change these from the menu.
	PrivateMinPlayers = 1,
	PrivateBotsDefault = true,
	PrivateFillToChoices = { 0, 8, 12, 16, 24 },
	SettingsCooldown = 0.5,
}

--------------------------------------------------------------------------
-- Performance monitoring (Phase 10, Services/PerfService)
--------------------------------------------------------------------------
Config.Performance = {
	SampleInterval = 2, -- seconds between server samples
	LowFpsWarn = 45, -- warn in Output when server FPS stays below this...
	LowFpsSamples = 3, -- ...for this many samples in a row
}

--------------------------------------------------------------------------
-- Release (Phase 10)
--------------------------------------------------------------------------
Config.Release = {
	-- Shown in the menu. Bump it every time you publish (major.minor.patch).
	Version = "0.10.0",
	-- The F3 debug overlay always works in Studio. In a live game it only
	-- opens when this is true (leave false for players).
	DebugHudInLive = false,
}

return Config
