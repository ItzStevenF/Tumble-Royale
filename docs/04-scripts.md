# Script reference

One line per file. Each file also starts with a header comment explaining it in more detail.

## Shared (`src/shared` -> ReplicatedStorage.Shared)
| File | Purpose |
|------|---------|
| `Config.luau` | Every tuning number (world, movement, surfaces, camera, validation). |
| `Tags.luau` | CollectionService tag names + which attributes each reads. |
| `Remotes.luau` | Declares/creates RemoteEvents. `Remotes.init()` (server), `Remotes.get(name)`. |
| `MovementStateMachine.luau` | Pure movement state logic (dive, slide, stumble, recover, stagger). Unit-tested. |
| `MathUtil.luau` | Pure math helpers (smoothing, flat vectors, stun time). Unit-tested. |
| `Spring.luau` | Critically damped spring (camera FOV). Unit-tested. |
| `Signal.luau` | Tiny in-process event object. |

## Server (`src/server` -> ServerScriptService.Server)
| File | Purpose |
|------|---------|
| `init.server.luau` | Boots services in order. |
| `Services/WorldService.luau` | Gravity, respawn time, collision groups. |
| `Services/CharacterService.luau` | Character setup on spawn, disables unused Humanoid states, fall-off-map check. |
| `Services/SurfaceService.luau` | Slippery, Conveyor, Spinner, MovingPlatform, Hazard tags. |
| `Services/MovementValidator.luau` | Logs sustained impossible speeds (no punishment yet). |
| `Services/TestArenaBuilder.luau` | Builds the Phase 1 movement test arena at runtime. |

## Client (`src/client` -> StarterPlayerScripts.Client)
| File | Purpose |
|------|---------|
| `init.client.luau` | Boots controllers and wires them. |
| `Controllers/InputController.luau` | Dive action (Ctrl/E, X/B, touch DIVE), F3 debug toggle. |
| `Controllers/MovementController.luau` | Drives the local character each frame; public API for knockback, launch, drift. |
| `Controllers/SurfaceEffects.luau` | Bouncy, Knockback, WindZone effects on the local character. |
| `Controllers/CameraController.luau` | Zoom range, raised focus, FOV spring, shake. |
| `Controllers/DebugHud.luau` | Movement debug overlay. |

## Tests (`tests/`, run with Lune, not part of the game)
| File | Purpose |
|------|---------|
| `run.luau` | Runs every `*.spec.luau` with Roblox datatypes injected. |
| `TestKit.luau` | Minimal assertions. |
| `MovementStateMachine.spec.luau`, `MathUtil.spec.luau` | Unit tests. |
| `check-place.luau` | Opens the built `.rbxl`, checks expected scripts exist and every script compiles. |
