--!strict
--[[
	MatchState
	==========
	Names shared by the server's match loop and the client HUD.

	The server publishes the match state as ATTRIBUTES on the folder
	ReplicatedStorage.MatchState. Attributes replicate automatically and a
	player who joins mid-match sees the current values straight away, so
	no "catch me up" remote is needed.

	Folder attributes (all written by MatchService only):
	  Phase            one of MatchState.Phase
	  PhaseEndsAt      workspace:GetServerTimeNow() when this phase ends (0 = open)
	  Round, TotalRounds
	  IsFinal          true during the final round
	  MapName, ModeName, Objective
	  QualifyTarget    how many qualify this round
	  QualifiedCount   how many have qualified so far
	  CounterText      custom HUD counter text (e.g. "ALIVE 7"); "" = default
	  ContestantCount  players in this round
	  Message          short line for the top banner
	  ChampionName     display name of the last champion ("" if none)

	Player attributes:
	  MatchStatus      one of MatchState.Status
	  Frozen           true while the server holds the player in place
	                   (intro / countdown); the client stops moving them
	  FinishPlace      place in the current round (Race), 0 if none
	  MatchPlace       final place in the current/last match (1 = champion),
	                   0 while still in it; set just BEFORE MatchStatus
	                   changes to Eliminated or Champion
	  MatchSize        how many started that match
	  Crowned          true while this player is the reigning champion
	  Crowns           matches ever won (saved; set by ProgressionService)
	  Coins, Level     saved currency and level (set by ProgressionService)
	  VictoryStyle     equipped qualify-burst item id (AppearanceService)
	  Ready            true once the player pressed PLAY; only ready
	                   players are picked for a match (stays true between
	                   matches until they leave the queue)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchState = {}

MatchState.FOLDER_NAME = "MatchState"

MatchState.Phase = {
	Lobby = "Lobby", -- waiting for enough players
	Intermission = "Intermission", -- countdown in the lobby before a match
	Intro = "Intro", -- map + rules shown, players frozen at the start
	Countdown = "Countdown", -- 3, 2, 1
	Playing = "Playing",
	Results = "Results", -- who qualified this round
	Champion = "Champion", -- match over, celebrate
}

MatchState.Status = {
	Lobby = "Lobby", -- in the lobby, will join the next match
	Waiting = "Waiting", -- joined during a match, plays the next one
	Contestant = "Contestant", -- playing the current round
	Qualified = "Qualified", -- finished / survived this round
	Eliminated = "Eliminated", -- out of this match
	Champion = "Champion", -- won the match
}

MatchState.Attr = {
	Status = "MatchStatus",
	Frozen = "Frozen",
	FinishPlace = "FinishPlace",
	MatchPlace = "MatchPlace",
	MatchSize = "MatchSize",
	Crowned = "Crowned",
	Crowns = "Crowns",
	Ready = "Ready",
	Coins = "Coins",
	Level = "Level",
	VictoryStyle = "VictoryStyle",
}

-- Server: create the folder (idempotent). Client: wait for it.
function MatchState.getFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild(MatchState.FOLDER_NAME)
	if folder then
		return folder :: Folder
	end
	if RunService:IsServer() then
		local created = Instance.new("Folder")
		created.Name = MatchState.FOLDER_NAME
		created.Parent = ReplicatedStorage
		return created
	end
	return ReplicatedStorage:WaitForChild(MatchState.FOLDER_NAME) :: Folder
end

function MatchState.getStatus(player: Player): string
	return player:GetAttribute(MatchState.Attr.Status) or MatchState.Status.Lobby
end

-- True while the player is actually playing a round (not watching).
function MatchState.isInRound(player: Player): boolean
	local status = MatchState.getStatus(player)
	return status == MatchState.Status.Contestant or status == MatchState.Status.Qualified
end

return MatchState
