--[[
	WorldService
	============
	Global physics settings: gravity, respawn time and collision groups.

	Collision groups
	  "Contestants"   every character part
	  "Zones"         invisible trigger volumes (wind zones etc.); collide
	                  with nothing, but still fire queries.
]]

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local WorldService = {}

WorldService.Groups = {
	Contestants = "Contestants",
	Zones = "Zones",
}

local function registerGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

function WorldService.init()
	workspace.Gravity = Config.World.Gravity
	Players.RespawnTime = Config.World.RespawnTime
	workspace.FallenPartsDestroyHeight = Config.World.FallKillY - 40

	registerGroup(WorldService.Groups.Contestants)
	registerGroup(WorldService.Groups.Zones)

	PhysicsService:CollisionGroupSetCollidable(
		WorldService.Groups.Contestants,
		WorldService.Groups.Contestants,
		Config.World.PlayerCollisions
	)
	-- Zones never physically block anything.
	for _, group in { "Default", WorldService.Groups.Contestants, WorldService.Groups.Zones } do
		PhysicsService:CollisionGroupSetCollidable(WorldService.Groups.Zones, group, false)
	end
end

return WorldService
