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

## Planned for later phases (interfaces fixed now)
- `RoundService` (server): lobby -> intro -> countdown -> play -> results -> next round / champion. Picks a map + mode, asks the mode who qualified.
- Game modes: `src/server/GameModes/<Name>.luau`, each returning `{ name, minPlayers, setup(ctx), onPlayerFinished?, update?(dt), isOver(), getQualifiers(), cleanup() }`.
- Maps: `src/server/Maps/<Name>.luau` builders (code-built geometry, tags for behaviour) or Studio-built models in `ServerStorage.Maps`, each with a `Spawns` folder, optional `Finish` part and metadata attributes.
