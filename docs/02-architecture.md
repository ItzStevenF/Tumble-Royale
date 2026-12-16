# Technical architecture

## Rojo mapping
| Folder | In the game | Runs on |
|-------|-------------|---------|
| `src/shared` | `ReplicatedStorage.Shared` | both |
| `src/server` | `ServerScriptService.Server` (Script) | server |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` (LocalScript) | each client |

`default.project.json` also sets StarterPlayer jump/walk defaults, Workspace gravity and Lighting.

## Boot
- Server: `init.server.luau` creates remotes (`Shared/Remotes`), then calls `init()` on every service in `SERVICE_ORDER`, then `start()` on each in its own thread.
- Client: `init.client.luau` calls `init()` on each controller and wires signals between them.

## Who owns what
| Concern | Owner | Why |
|--------|-------|-----|
| Local character movement | Client (`MovementController`) | Roblox gives each player network ownership of their character. Responsiveness first. |
| Movement validation | Server (`MovementValidator`) | Catch speed hacks. Phase 1 logs only. |
| Moving obstacles (spinners, platforms) | Server physics, server network owner | Same motion for everyone; nobody can grab ownership. |
| Bounce pads, knockback parts, wind | Client (`SurfaceEffects`) | Acts on the owner's character instantly. |
| Slippery floors, conveyors | Physics (server sets properties) | Humanoids honour floor friction and anchored-part velocity natively. |
| Hazards (lava, slime) | Server (`SurfaceService`) | Outcome decisions are server-side. |
| Rounds, qualification, elimination, data | Server (Phase 2+) | Never trust the client for outcomes. |

## Movement design
Humanoid-based. The default Roblox ControlModule reads input on every platform and calls `Humanoid:Move`. Right after it each frame (`BindToRenderStep` at Input+1), `MovementController`:
1. checks the ground (Humanoid FloorMaterial, or a spherecast in custom states),
2. updates the pure state machine (`Shared/MovementStateMachine`),
3. in Normal: ramps WalkSpeed, folds wind drift into the move, handles coyote time / jump buffer,
4. in Diving/Sliding/Stumbling: switches the Humanoid to the `Physics` state and drives the root part directly; an `AlignOrientation` tilts the body for dives and stands it up when recovering.

States: Normal, Diving, Sliding, Stumbling, Recovering, Staggered. The machine is pure Luau and unit-tested with Lune.

## Map features by tag
Tag parts in Studio; systems pick them up at any time (maps can load at runtime). Full table in `src/shared/Tags.luau` and `08-map-building-guide.md`.

## Remotes
Declared in one place, `src/shared/Remotes.luau`. Server creates; clients wait. Never trust client arguments.

## Collision groups
`Contestants` (characters; collide with each other if `Config.World.PlayerCollisions`), `Zones` (trigger volumes, collide with nothing).

## Match flow (Phase 2)
```
Lobby ─(enough players)─▶ Intermission ─▶ for each round:
   pick map (MapRotation) ─▶ MapLoader.load ─▶ spawns (frozen)
   Intro ─▶ Countdown ─▶ Playing (mode runs) ─▶ Results
─▶ Champion ─▶ Lobby
```
- `Services/MatchService.luau` owns the loop. Everything is decided on the server.
- State for clients is published as attributes on `ReplicatedStorage.MatchState` (names in `Shared/MatchState.luau`); per-player `MatchStatus`, `Frozen`, `FinishPlace` attributes; one-off moments through the `MatchEvent` remote. Late joiners read the attributes, so no catch-up logic.
- Round sizes come from `Shared/MatchRules.luau`; `targetFor` adapts when players leave.

### Game modes
`src/server/GameModes/<Name>.luau`. The full interface is documented at the top of `GameModes/init.luau`. In short a mode gets a context (`map`, `contestants`, `qualifyTarget`, `isFinal`, `qualify(p)`, `eliminate(p)`, `sendToLobby(p)`, `setCounter(text)`) and implements `start`, `update(dt)`, `isOver`, `onPlayerRemoved`, `onFall`, `getResults`, `cleanup`, optional `timeUp`.

### Maps
`src/server/Maps/<Name>.luau` returns a definition (`id`, `mode`, `rounds`/`final`, player limits, `timeLimit`, `build(model, origin)`, optional `fallEliminates` and `start(loaded, ctx)` hook for map behaviour during the round), or names a Studio model in `ServerStorage.Maps`. See `08-map-building-guide.md`.

### Falls and checkpoints
`CharacterService.reportFall(player, reason)` is the single entry point (void or hazard). `RespawnService` handles it: the current round's `onFall` first (e.g. eliminate in survival), otherwise back to the last `Checkpoint`, otherwise a normal respawn.

## World layout
| Place | Where | Built by |
|------|-------|---------|
| Lobby | `Config.Places.LobbyCenter` (0, 0, -240) | `LobbyBuilder` |
| Test arena | origin, along +Z | `TestArenaBuilder` |
| Match maps | `Config.Places.ArenaOrigin` (800, 0, 0) in `workspace.Arena` | `MapLoader` |

## Modes and finals (Phase 4)
- Race: first N to a `Finish` volume qualify. Falls respawn at the last checkpoint unless the map sets `fallEliminates`.
- Survival: falls knock you out (sent to the lobby, where they can spectate). The round ends at N alive, or on the timer (all standing qualify).
- A final needs one winner. If a final ends with several qualified, `MatchService.runMatch` replays it with them (max `Config.Match.MaxExtraFinals`, then the first listed wins).
- Rotation (`MapRotation.pick`) avoids recent maps, then prefers a different mode than last round.

## Spectating and placement (Phase 5)
- Client-side: `SpectateController` sets `workspace.CurrentCamera.CameraSubject` to the watched player's Humanoid, so the default camera follows them. It tells the server through the `Spectate` remote (userId, 0 = stop).
- Server-side: `SpectateService` checks the request (watcher not in the round, target in the round, rate-limited) and sets `watcher.ReplicationFocus` to the target's root so the arena streams around them.
- Placement lives on player attributes `MatchPlace` and `MatchSize`, set by `MatchService` before a status change so the client reads them in the same update. Places count down as players are knocked out; a group knocked out together at round end shares a place.
- `CelebrationService` owns cosmetics of winning and losing: crown (`Crowned`, `Crowns` attributes), confetti, knockout burst.

## Contestants and AI bots (Phase 8)
- A contestant is a `Player` or a bot. `Match/Contestants.luau` lists both (`all()`, `fromPart(hit)`, `byUserId(id)`, `isBot(x)`, `isPresent(x)`). Anything that used to loop `Players:GetPlayers()` for gameplay (void check, hazards, crumble tiles, rising slime, crowns, spectating, the match loop) now uses it. Anything about saving or remotes skips bots.
- `Bots/Bot.luau` looks like a Player to the match code: `Name`, `DisplayName`, negative `UserId`, `Character`, `SetAttribute`/`GetAttribute`/`GetAttributeChangedSignal`, `CharacterAdded`. Its attributes live on a Folder in `ReplicatedStorage.Bots` so clients can read status and spectate it (`Shared/BotDirectory.luau`). Characters are standard R15 rigs under `workspace.BotCharacters`, owned by the server.
- `Bots/BotBrain.luau` decides (about 10 times a second, spread across frames by `BotService`); `Bots/BotBody.luau` senses (raycasts for floor, gaps, walls, open doors; nearby `Knockback` parts) and acts (`Humanoid:Move`, jump) and mirrors the client-side surface physics for knockback and bounce pads. Decision maths is in `Shared/BotLogic.luau`.
- `BotService` makes bots (`fill`), gives them a plan each round from the map's `botRoute` / `botArea` (`startRound`), and removes them after the match (`clear`). Dead bots respawn at their checkpoint (or the lobby) after `Config.Bots.RespawnDelay`.
- `MatchmakingService` publishes `ServerType`, `PrivateOwner`, `BotsEnabled`, `BotFillTo` on the MatchState folder and answers `minPlayers()` and `botsFor(humans)` for `MatchService`. The private-server owner changes settings with the `MatchSettings` remote (validated, rate-limited).

## Team mode and new maps (Phase 9)
- `GameModes/Team.luau` follows the normal mode interface. `new()` collects the map's `PaintTile` parts and splits `ctx.contestants` with `TeamLogic.teamCount` / `shuffled` / `assign`. `update()` raycasts under each contestant every 0.15 s and repaints the tile; `finish()` ranks teams (`TeamLogic.rank`, ties go to the lower team number), knocks out the last one and calls `ctx.qualify` for everyone else. `onFall` returns false so the normal checkpoint respawn happens. It sets the attribute `Team` on each contestant (the client hint reads it) and a `Highlight` named `TeamGlow` on the character.
- Because a whole team goes out, the number who qualify can differ a little from the round plan. `MatchRules.targetFor` works from whoever is left, so later rounds adapt.
- `SurfaceService.setupRocker` drives both `Swinger` (pivot at the part's top) and `Tilter` (pivot at its centre): a servo `HingeConstraint` whose `TargetAngle` follows a sine each Heartbeat.
- Food Avalanche uses a map `start()` hook to spawn server-owned, unanchored food pieces tagged `Knockback`; the hook removes them when they reach the bottom, fall off or get old, and `cleanup()` removes the folder.
- `Cosmetics.Collections` lists themed sets; `Cosmetics.byCollection(id)` and `collectionName(item)` read them. Items with no `collection` are "Classic".

## Crown mode (after Phase 10)
- `GameModes/Crown.luau` moves the map's `CrownZone` model between `def.crownSpots` with `PivotTo` (non-colliding, so teleporting it is safe), flashing it for 3 s before each hop. Every 0.2 s it adds crown time to contestants whose root is in the circle (`CrownLogic.inZone`), at half speed if more than 4 are inside. Reaching `crownGoal` calls `ctx.qualify`; `timeUp()` fills the rest with `CrownLogic.fill` (most crown time first, zero never qualifies).
- Attributes `CrownTime` / `CrownGoal` on each contestant drive the HUD hint. Bots get a crown plan (`BotService.crownPlan`): the survive plan plus `goal` (the zone's part); `BotBrain._survive` heads for it only after a reaction delay once it moves.

## Hot Bomb mode (after Phase 10)
- `GameModes/Bomb.luau` hands `BombLogic.bombCount(n, target)` bombs to random contestants at GO (players minus target, at most half, none when solo). A bomb is a non-colliding ball welded over the holder's head, re-attached after a respawn. Every 0.1 s each holder who has held theirs for `GIVE_GRACE` passes it to the closest bomb-free contestant within `PASS_RANGE` who hasn't just passed one (`NO_RETURN`). At `timeUp()` holders are eliminated (with a harmless explosion) and everyone else qualifies. A holder leaving the game passes the bomb to a random free player.
- Attribute `HasBomb` on each contestant drives the HUD hint and what bots see. Bots get a bomb plan (`BotService.bombPlan`): the survive plan plus `bomb = true` and `others = Contestants.all`. `BotBrain._bomb` chases a bomb-free player while holding (`BombLogic.pickChase`, re-picked after a reaction delay) and runs from holders within 18 studs while not (`BombLogic.fleePoint`, inside the arena).

## Collection mode (after Phase 10)
- `GameModes/Collect.luau` keeps `collectAtOnce` glowing stars at random `collectSpots` (`CollectLogic.pickSpot`), in a Folder `Collectibles` inside the map. Every 0.1 s a contestant whose root is within reach of a star (`CollectLogic.inReach`) takes it; it comes back `collectRespawn` s later at another spot. Reaching `collectGoal` calls `ctx.qualify`; `timeUp()` fills the rest by most stars (`CollectLogic.fill`, zero never qualifies). Falls respawn you and you keep your stars.
- Attributes `Collected` / `CollectGoal` drive the HUD hint. Bots get a collect plan (`BotService.collectPlan`): the survive plan plus `collect` (reads the folder) and `via` (the map's optional `botVia` waypoint function). `BotBrain._collect` notices stars after a reaction delay and picks one it could walk to (`CollectLogic.pickItem`).

## Pad Grab mode (after Phase 10)
- `GameModes/Pads.luau` builds one dark pad per `padSpots` entry in a Folder `GrabPads` inside the map. States: `roam` (pads drift through soft colours for `padRoam` seconds) then `grab`: `PadLogic.padsFor(alive, target, padCut)` pads light up (`Lit = true`) and every 0.1 s `PadLogic.claim` hands each free lit pad to the closest contestant standing on it who has none (`Claimed = true`, gold). Step off and you lose it. After `padGrab` s, `PadLogic.knockOuts` removes everyone without a pad, farthest first, never below the target; then a short `result` pause and back to `roam`. When alive <= target the rest qualify; `timeUp()` qualifies everyone left. Falls respawn you.
- Attributes `PadState` / `HasPad` drive the HUD hint. Bots get a pads plan (`BotService.padsPlan`): the survive plan plus `pads` (reads the folder) and `padRadius`. `BotBrain._pads` notices the lit pads after a reaction delay, heads for a free one (`CollectLogic.pickItem`), picks again after a short delay if someone claims it first, and stands still once on it.

## Freeze Tag mode (after Phase 10)
- `GameModes/Freeze.luau` picks `FreezeLogic.frosterCount(n, freezeShare)` Frosters at random (at least 1, never everyone, none when solo); everyone else is a Runner. Role is the player attribute `FreezeRole` (`froster`, `runner` or `frozen`); Frosters get a blue `FrostGlow` highlight. After a 3 s grace, every 0.1 s a Froster within `freezeRange` of a Runner freezes them: `Frozen` is set (so input and bots stop), the root is anchored and a see-through, non-colliding `FreezeIce` block is put round them. A frozen Runner with a free Runner within `thawRange` fills `ThawProgress` (`FreezeLogic.thaw`, full after `thawTime` s, drains twice as fast when nobody helps) and is freed at 1. The round ends early when every Runner is frozen. At the end `FreezeLogic.outcome` decides: Frosters qualify if every Runner is frozen (or none stayed), otherwise the free Runners qualify and everyone else is out. Falls respawn you, still frozen if you were.
- Bots get a freeze plan (`BotService.freezePlan`): the survive plan plus `freeze = true` and `others = Contestants.all`. `BotBrain._freeze` reads only `FreezeRole` (what players see as the glow and the ice). A Froster chases a Runner (`BotBrain._chase`, the same chase Hot Bomb holders use); a Runner flees Frosters within 18 studs (`BotBrain._flee`) and otherwise, after a reaction delay, walks to a frozen Runner within 26 studs and stands by them until they thaw.

## Watcher light (Midnight Museum)
- A race map can run a "freeze when it looks" light from its own `start()`. `StatueLogic` (unit-tested) cycles `go` (green) -> `warn` (amber, 0.9 s) -> `stop` (red). In red, after a 0.35 s grace, any contestant whose root moves faster than 4 studs/s sideways is caught: `RespawnService.teleport` to their last checkpoint, then 2 s of immunity. The map writes the phase to the eye part's `Light` attribute and colours every lamp.
- Bots: a map def with `botLight = "<part name>"` makes `BotService.racePlan` add `light` to the plan. `BotBrain._obeyLight` reads that attribute (what the colour shows) and, after the bot's reaction time, stops for amber/red and starts again for green (`StatueLogic.botReaction`). A bot that misses the amber stops late and can be caught. While it holds still, its stuck timer is reset so it doesn't hop.

## Security and performance (Phase 10)
- The server trusts the client with its own character's movement (Roblox's normal network ownership), so it checks the result instead. `MovementValidator` samples each root part every `CheckInterval` and asks the pure `MovementCheck.step` for a verdict. A teleport is a sideways jump bigger than `MinTeleportDistance` at more than `TeleportSpeed`; speeding is over `SuspiciousSpeed` for `SustainTime`. Distances are measured from the previous sample; samples where the character didn't move don't restart the clock, so a lag freeze followed by a burst isn't a teleport.
- On a strike the player is moved back to the last honest spot (sideways only, velocity zeroed, the client told through `Teleported`). `isTrusted(player)` is false for 3 s after a strike; `Race` checks it before counting a finish. Strikes fade one every `StrikeDecay` seconds; `KickStrikes` (0 = off) kicks.
- Server moves: `RespawnService.teleport` calls `MovementValidator.expectMove(player, target)`. For `GraceTime` the character may be near its old spot (the move hasn't reached the client) or within `GraceRadius` of the target; landing there resets the check. Anywhere else is still judged.
- Remotes: every client-to-server remote validates types and is cooled down or rate-limited (`Shared/RateLimiter.luau` for `GetLeaderboards`).
- `PerfService` publishes `ServerFps` and `ServerAwakeParts` on the MatchState folder and warns after `Config.Performance.LowFpsSamples` slow samples.
- `Config.Release` holds the version shown on the menu and whether the F3 overlay works in live games.

## Data, progression and cosmetics (Phase 7)
- One DataStore record per player (`Config.Data.StoreName`), shape in `Shared/PlayerData.luau`: coins, xp, crowns, stats, owned item ids, equipped item per category, settings, challenges. `PlayerData.reconcile` cleans anything old or broken, so adding a field or item never breaks old saves.
- `DataService` is the only code that touches the DataStore. Others call `DataService.get(player)` / `DataService.update(player, fn)` and listen to `DataService.Changed(player, key)`.
- Session lock: the record stores `{ job, time }`; another server only takes it over after `Config.Data.LockTimeout` seconds. Saves on leave release the lock.
- `ProgressionService` listens to `MatchService.RoundEnded` / `MatchEnded`, pays rewards (`Progression.matchRewards`), updates stats and challenges, publishes `Coins`/`Level`/`VictoryStyle` attributes and pushes a profile snapshot to the owner through `ProfileUpdate` (throttled).
- Clients ask for changes through one RemoteFunction, `ProfileRequest(action, arg)` with action `buy` / `equip` / `claim` / `settings`; `InventoryService` validates everything (item exists, price, level, ownership, category, rate limit) and answers `{ ok, message }`.
- `AppearanceService` dresses characters from the equipped items; it reapplies on respawn, on equip and when the crown comes or goes.
- To add a cosmetic: add an entry to `Shared/Cosmetics.luau`. Hats also need a builder in `AppearanceService` (keyed by the item's `style`). Ids are saved, so never rename or reuse an id.

