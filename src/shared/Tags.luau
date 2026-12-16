--!strict
--[[
	Tags
	====
	CollectionService tag names used by map builders. Tag a part in Studio
	(Properties > Tags, or the Tag Editor) and the matching system makes it
	behave. Optional attributes on the part fine-tune it.

	Tag                 Attributes (all optional)            Who runs it
	------------------  -----------------------------------  -----------
	Slippery            Friction, FrictionWeight             server (physics)
	Bouncy              Power (number, up speed)             client
	WindZone            Direction (Vector3), Strength        client + bots
	LowGravity          Gravity (0..1 of normal) inside the  client + bots
	                    zone box
	Sticky              SpeedFactor (0..1) while standing on  client + bots
	Conveyor            Speed (number, along LookVector)     server
	Spinner             Speed (rad/s), Axis ("X"|"Y"|"Z")    server
	MovingPlatform      Travel (studs), Period (s), Axis     server
	Knockback           Force, Up                            client
	Hazard              (none) touching it eliminates/kills  server
	Swinger             Amplitude (deg), Period (s), Phase,  server
	                    Axis ("X"|"Z", hinge axis)
	Tilter              Amplitude (deg), Period (s), Phase,  server
	                    Axis ("X"|"Z"); rocks about its centre
	PaintTile           (none) floor tile Team mode paints    server (Team mode)
	Checkpoint          Order (number, higher = further)     server
	Finish              (none) race finish volume            server (Race mode)
	Teleporter          Destination (Vector3),               server
	                    SetCheckpoint (bool)
	Crumble             Delay (s before it drops),           server
	                    Respawn (s, 0 = never comes back)
	BreakableDoor       (none) bursts open when a contestant  server
	                    runs into it; untagged doors stay shut

	Spinner, MovingPlatform, Swinger and Tilter parts must be UNANCHORED. The server drives
	them with physics constraints so standing characters ride along
	correctly. Everything else can be anchored.
]]

local Tags = {
	Slippery = "Slippery",
	Bouncy = "Bouncy",
	WindZone = "WindZone",
	LowGravity = "LowGravity",
	Sticky = "Sticky",
	Conveyor = "Conveyor",
	Spinner = "Spinner",
	MovingPlatform = "MovingPlatform",
	Knockback = "Knockback",
	Hazard = "Hazard",
	Swinger = "Swinger",
	Tilter = "Tilter",
	PaintTile = "PaintTile",
	Checkpoint = "Checkpoint",
	Finish = "Finish",
	Teleporter = "Teleporter",
	Crumble = "Crumble",
	BreakableDoor = "BreakableDoor",
}

return Tags
