--[[
	InputController (client)
	========================
	Game actions that aren't covered by Roblox's default controls.
	Movement and jump use Roblox's built-in ControlModule (WASD / arrows,
	touch thumbstick + jump button, gamepad left stick + A), which already
	works on every platform.

	Actions added here:
	  Dive   PC: Left Ctrl or E   Gamepad: X or B   Touch: on-screen DIVE button
	  Debug  PC: F3 toggles the debug overlay (Studio only by default)

	Uses ContextActionService because it creates the touch button for us and
	routes gamepad/keyboard through one callback. If we later move to the
	new Input Action System, only this file changes.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Signal)

local InputController = {}
InputController.Dive = Signal.new()
InputController.ToggleDebug = Signal.new()

local DIVE_ACTION = "TumbleDive"
local DEBUG_ACTION = "TumbleDebug"

local function onDive(_name: string, inputState: Enum.UserInputState, _input: InputObject)
	if inputState == Enum.UserInputState.Begin then
		InputController.Dive:Fire()
	end
	-- Sink so Ctrl / X don't also trigger other bindings.
	return Enum.ContextActionResult.Sink
end

local function onDebug(_name: string, inputState: Enum.UserInputState, _input: InputObject)
	if inputState == Enum.UserInputState.Begin then
		InputController.ToggleDebug:Fire()
	end
	return Enum.ContextActionResult.Pass
end

function InputController.init()
	ContextActionService:BindAction(
		DIVE_ACTION,
		onDive,
		true, -- create a touch button on mobile
		Enum.KeyCode.LeftControl,
		Enum.KeyCode.E,
		Enum.KeyCode.ButtonX,
		Enum.KeyCode.ButtonB
	)
	ContextActionService:SetTitle(DIVE_ACTION, "DIVE")
	-- Phase 6 replaces this with a custom-styled button.

	ContextActionService:BindAction(DEBUG_ACTION, onDebug, false, Enum.KeyCode.F3)
end

-- Rounds / menus call this to stop gameplay input (e.g. during countdowns).
function InputController.setGameplayEnabled(enabled: boolean)
	if enabled then
		ContextActionService:BindAction(
			DIVE_ACTION,
			onDive,
			true,
			Enum.KeyCode.LeftControl,
			Enum.KeyCode.E,
			Enum.KeyCode.ButtonX,
			Enum.KeyCode.ButtonB
		)
		ContextActionService:SetTitle(DIVE_ACTION, "DIVE")
	else
		ContextActionService:UnbindAction(DIVE_ACTION)
	end
end

return InputController
