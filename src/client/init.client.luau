--[[
	Client entry point
	==================
	Lives in StarterPlayer.StarterPlayerScripts.Client (see
	default.project.json). Starts the client controllers and wires them
	together. Controllers talk through Signals and small public functions,
	never through globals.
]]

local Controllers = script:WaitForChild("Controllers")

local InputController = require(Controllers.InputController)
local MovementController = require(Controllers.MovementController)
local SurfaceEffects = require(Controllers.SurfaceEffects)
local CameraController = require(Controllers.CameraController)
local DebugHud = require(Controllers.DebugHud)
local MatchHud = require(Controllers.MatchHud)
local SpectateController = require(Controllers.SpectateController)
local MenuController = require(Controllers.MenuController)
local ResultsController = require(Controllers.ResultsController)
local ProfileController = require(Controllers.ProfileController)
local ProfileHud = require(Controllers.ProfileHud)

local Panels = script:WaitForChild("Ui"):WaitForChild("Panels")

InputController.init()
MovementController.init()
SurfaceEffects.init(MovementController)
CameraController.init(MovementController)
DebugHud.init(MovementController, InputController)
MatchHud.init()
SpectateController.init()
ProfileController.init()
-- Phase 7 panels replace the menu's "coming soon" cards.
MenuController.setPanel("CUSTOMIZE", require(Panels.Customize)(ProfileController))
MenuController.setPanel("SHOP", require(Panels.Shop)(ProfileController))
MenuController.setPanel("CHALLENGES", require(Panels.Challenges)(ProfileController))
MenuController.setPanel("LEADERBOARDS", require(Panels.Leaderboards)())
MenuController.setPanel("FRIENDS", require(Panels.Friends)())
MenuController.init()
ResultsController.init(MenuController.setReady)
ProfileHud.init(ProfileController)

InputController.Dive:Connect(MovementController.requestDive)

print("[TumbleRoyale] Client started")
