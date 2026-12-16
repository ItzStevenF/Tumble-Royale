# CLAUDE.md: Tumble Royale

Read this first. It tells an AI agent (Claude Code or similar) everything needed to pick up this project.

## What this is

Tumble Royale is an original multiplayer party battle royale for Roblox: chaotic obstacle courses and survival rounds, players eliminated round by round until one champion remains. Inspired by the genre (Fall Guys-like), but every character, map, sound, name and layout must be original. Never copy Fall Guys assets, map geometry, music or branding.

The owner's full brief is in `docs/00-original-brief.md` (verbatim) and summarised in `docs/01-game-design.md`. The owner's priority order is: fun gameplay, responsive movement, reliable multiplayer, replayability, visuals, performance, customization, progression, more content, monetization.

## Golden rules

1. **Nothing here has been playtested in Roblox Studio yet** unless `docs/06-testing.md` says so. Code was written and checked outside Studio (lint, format, unit tests, place build). Treat every phase as "written, build-checked, not Studio-tested" until someone runs its checklist.
2. Never claim a feature is tested unless it actually ran in Studio. Record results in `docs/06-testing.md`.
3. Server is authoritative for outcomes (qualification, elimination, currency, data). The client owns its own character's physics (Roblox default), so movement code runs on the client and the server validates.
4. All tuning numbers go in `src/shared/Config.luau`, never hard-coded in systems.
5. Map behaviour comes from CollectionService tags + attributes (`src/shared/Tags.luau`), not per-map scripts.
6. Keep the code modular: one service/controller per file, each with a header comment explaining what it does.
7. Update the docs in `docs/` when you change behaviour, and tick the testing checklist when you verify something.

## Toolchain

Tools are pinned in `rokit.toml` (Rojo 7.7.1, Selene 0.33.0, StyLua 2.7.0, Lune 0.11.2).

```bash
rokit install                                   # once, installs the pinned tools
rojo build -o build/TumbleRoyale.rbxl           # build a place file
rojo serve                                      # live-sync into Studio (Rojo plugin)
selene src                                      # lint (uses roblox_offline.yml std)
stylua src                                      # format (stylua --check src to verify)
lune run tests/run                              # unit tests for pure modules
lune run tests/check-place                      # checks the built place: structure, every script compiles, require paths resolve
```

Run all five checks before every commit. `build/` is git-ignored.

## How to test in Studio (short version)

1. Install the Rojo Studio plugin (Studio > Toolbox > Plugins, search "Rojo", by rojo-rbx). Or open `build/TumbleRoyale.rbxl` directly.
2. Run `rojo serve` in this folder, open a new Baseplate in Studio, click Rojo > Connect.
3. Delete the default Baseplate part and SpawnLocation (the lobby, test arena and match maps build themselves at runtime).
4. Press Play (solo) or Test > Clients and Servers (2+ players) and follow the checklist for the current phase in `docs/06-testing.md`.

Full step by step: `docs/06-testing.md`.

## Layout

```
default.project.json        Rojo mapping (see below)
src/shared/   -> ReplicatedStorage.Shared              (both sides)
src/server/   -> ServerScriptService.Server            (init.server.luau + Services/)
src/client/   -> StarterPlayer.StarterPlayerScripts.Client (init.client.luau + Controllers/)
src/first/    -> ReplicatedFirst (LoadingScreen.client.luau)
tests/        Lune unit tests and place checks (not synced into the game)
docs/         Design, architecture, roadmap, testing, decisions
```

Server services: modules with optional `init()` (no yielding) and `start()`. Order is in `src/server/init.server.luau`.
Client controllers: modules with `init(...)`, wired in `src/client/init.client.luau`. Shared UI look is `src/client/Ui/Theme.luau`; player options are `src/client/Settings.luau`. Players must press PLAY (Ready attribute) to be put in a match; set `Config.Match.RequireReady = false` to skip that while testing.

Saved data: only `Services/DataService.luau` touches DataStores; everyone else uses `DataService.get/update`. Cosmetic ids are saved in player data, so never rename or reuse one. New saved fields go in `Shared/PlayerData.luau` (`new` and `reconcile`) with a test.

Players and bots: gameplay code must find contestants through `Match/Contestants.luau` (never `Players:GetPlayers()` / `GetPlayerFromCharacter` alone), or bots will be ignored. Code that saves data or fires a remote to someone must skip bots (`Contestants.isBot`). Bots must stay fair: only `Humanoid:Move` and jump, no reading hidden map data (like which doors are real). New maps should add a `botRoute` (race) or `botArea` (survival or team).

Crown maps: mode `"Crown"`, a `CrownZone` model and `crownSpots` (see `docs/08-map-building-guide.md`). Collection maps: mode `"Collect"`, `collectSpots`, optional `botVia`. Pad Grab maps: mode `"Pads"`, `padSpots` (one per pad, at least 24), `botArea`. Hot Bomb maps: mode `"Bomb"`, walled arena, `final = false`, `minPlayers >= 4`, `botArea`. Freeze Tag maps: mode `"Freeze"`, walled arena, `final = false`, `minPlayers >= 3`, `botArea` (see `SnowdriftYard.luau`). Team maps: mode `"Team"`, `final = false`, `minPlayers >= 4`, floor tiles tagged `PaintTile` (or `teamObjective = "collect"` with `collectSpots`, see `FireflyField.luau`). Cosmetic sets: give new items a `collection` listed in `Cosmetics.Collections`.

Server moves: anything that moves a character on the server goes through `RespawnService.teleport`, or calls `MovementValidator.expectMove(player, targetPosition)` first, or the movement check pulls the player back. Bump `Config.Release.Version` with each release; publishing and Roblox questionnaires are the owner's to do (`docs/09-release-checklist.md`).

Architecture detail: `docs/02-architecture.md`. Script-by-script reference: `docs/04-scripts.md`. Every map by mode, with its final/min-player/weight/time settings: `docs/10-map-list.md`, generated by `lune run tools/list-maps` (re-run it after adding or changing a map).

## Current status

See `docs/03-roadmap.md` for the full phase list and status of each phase. The latest phase written is listed at the top of that file.

## Next steps

Always: the next unchecked phase in `docs/03-roadmap.md`, and any open item in `docs/05-known-issues.md`. If the owner has playtested, fix reported issues before adding features.
