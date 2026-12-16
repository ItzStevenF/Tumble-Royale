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

InputController.init()
MovementController.init()
SurfaceEffects.init(MovementController)
CameraController.init(MovementController)
DebugHud.init(MovementController, InputController)
MatchHud.init()
SpectateController.init()
MenuController.init()
ResultsController.init(MenuController.setReady)

InputController.Dive:Connect(MovementController.requestDive)

print("[TumbleRoyale] Client started")
