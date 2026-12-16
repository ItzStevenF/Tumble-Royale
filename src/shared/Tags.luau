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
	WindZone            Direction (Vector3), Strength        client
	Conveyor            Speed (number, along LookVector)     server
	Spinner             Speed (rad/s), Axis ("X"|"Y"|"Z")    server
	MovingPlatform      Travel (studs), Period (s), Axis     server
	Knockback           Force, Up                            client
	Hazard              (none) touching it eliminates/kills  server
	Checkpoint          Order (number, higher = further)     server
	Finish              (none) race finish volume            server (Race mode)
	Teleporter          Destination (Vector3),               server
	                    SetCheckpoint (bool)

	Spinner and MovingPlatform parts must be UNANCHORED. The server drives
	them with physics constraints so standing characters ride along
	correctly. Everything else can be anchored.
]]

local Tags = {
	Slippery = "Slippery",
	Bouncy = "Bouncy",
	WindZone = "WindZone",
	Conveyor = "Conveyor",
	Spinner = "Spinner",
	MovingPlatform = "MovingPlatform",
	Knockback = "Knockback",
	Hazard = "Hazard",
	Checkpoint = "Checkpoint",
	Finish = "Finish",
	Teleporter = "Teleporter",
}

return Tags
