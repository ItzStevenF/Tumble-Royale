--[[
	PerfService (Phase 10)
	======================
	Keeps an eye on how hard the server is working, so a slow map or too
	many bots shows up while testing:

	  * every Config.Performance.SampleInterval seconds it counts server
	    frames (Heartbeat) and asks Workspace for the number of awake
	    (moving) physics parts
	  * publishes them as attributes on the MatchState folder:
	    ServerFps, ServerAwakeParts (the F3 debug overlay shows both)
	  * warns in Output when the server FPS stays under LowFpsWarn for
	    LowFpsSamples samples in a row, naming the current map

	It only measures; it never changes gameplay.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchState = require(ReplicatedStorage.Shared.MatchState)

local PerfService = {}

local cfg = Config.Performance

-- Latest numbers, for other services or a future admin panel.
PerfService.latest = { fps = 0, awakeParts = 0 }

function PerfService.start()
	local folder = MatchState.getFolder()
	local frames = 0
	RunService.Heartbeat:Connect(function()
		frames += 1
	end)
	local lowCount = 0
	task.spawn(function()
		while true do
			local started = os.clock()
			frames = 0
			task.wait(cfg.SampleInterval)
			local fps = math.floor(frames / (os.clock() - started) + 0.5)
			local okAwake, awake = pcall(function()
				return workspace:GetNumAwakeParts()
			end)
			PerfService.latest.fps = fps
			PerfService.latest.awakeParts = if okAwake then awake else 0
			folder:SetAttribute("ServerFps", fps)
			folder:SetAttribute("ServerAwakeParts", if okAwake then awake else nil)

			if fps < cfg.LowFpsWarn then
				lowCount += 1
				if lowCount == cfg.LowFpsSamples then
					warn(
						string.format(
							"[PerfService] Server FPS has been under %d for %d samples (now %d, awake parts %s, map %s)",
							cfg.LowFpsWarn,
							cfg.LowFpsSamples,
							fps,
							tostring(PerfService.latest.awakeParts),
							tostring(folder:GetAttribute("MapName") or "-")
						)
					)
				end
			else
				lowCount = 0
			end
		end
	end)
end

return PerfService
