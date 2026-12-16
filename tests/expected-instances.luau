-- Extra instances check-place.luau expects (added per phase).
return {
	-- Phase 2
	{ "ServerScriptService.Server.Services.RespawnService", "ModuleScript" },
	{ "ServerScriptService.Server.Services.LobbyBuilder", "ModuleScript" },
	{ "ServerScriptService.Server.Services.MatchService", "ModuleScript" },
	{ "ServerScriptService.Server.Match.MapLoader", "ModuleScript" },
	{ "ServerScriptService.Server.Match.MapRegistry", "ModuleScript" },
	{ "ServerScriptService.Server.GameModes", "ModuleScript" },
	{ "ServerScriptService.Server.GameModes.Race", "ModuleScript" },
	{ "ServerScriptService.Server.Maps.WarmUpDash", "ModuleScript" },
	{ "ServerScriptService.Server.Util.Build", "ModuleScript" },
	{ "ReplicatedStorage.Shared.MatchRules", "ModuleScript" },
	{ "ReplicatedStorage.Shared.MatchState", "ModuleScript" },
	{ "ReplicatedStorage.Shared.MapRotation", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchHud", "ModuleScript" },
	-- Phase 3
	{ "ServerScriptService.Server.Util.Obstacles", "ModuleScript" },
	{ "ServerScriptService.Server.Maps.SpinCity", "ModuleScript" },
	-- Phase 4
	{ "ServerScriptService.Server.Services.BreakablesService", "ModuleScript" },
	{ "ServerScriptService.Server.GameModes.Survival", "ModuleScript" },
	{ "ServerScriptService.Server.Maps.LastTile", "ModuleScript" },
	{ "ServerScriptService.Server.Maps.SlimeEscape", "ModuleScript" },
	{ "ServerScriptService.Server.Maps.DoorDisaster", "ModuleScript" },
	{ "ServerScriptService.Server.Maps.JumpFrenzy", "ModuleScript" },
	-- Phase 5
	{ "ServerScriptService.Server.Services.CelebrationService", "ModuleScript" },
	{ "ServerScriptService.Server.Services.SpectateService", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.SpectateController", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Ui.Theme", "ModuleScript" },
	-- Phase 6
	{ "ReplicatedFirst.LoadingScreen", "LocalScript" },
	{ "ServerScriptService.Server.Services.ReadyService", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Settings", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.MenuController", "ModuleScript" },
	{ "StarterPlayer.StarterPlayerScripts.Client.Controllers.ResultsController", "ModuleScript" },
}
