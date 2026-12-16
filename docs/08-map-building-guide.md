# Map building guide

Behaviour comes from **tags** and **attributes**, so builders can make maps in Studio without writing scripts.

How to tag: select a part > Properties > Tags > add the tag name exactly. Attributes: Properties > Attributes > `+`.

| Tag | Put it on | Attributes (optional) | Notes |
|-----|-----------|-----------------------|-------|
| `Slippery` | floor part or model | `Friction` (0.02), `FrictionWeight` (100) | Ice. Anchored OK. |
| `Bouncy` | pad part | `Power` (95) up speed | Triggers when standing/landing on it. |
| `WindZone` | invisible box part | `Direction` (Vector3, world), `Strength` (14) | Set CanCollide off, CanTouch off, CollisionGroup `Zones`, Transparency ~0.9. |
| `LowGravity` | invisible box part | `Gravity` (0.55 = 55% of normal) | Same settings as a wind zone. Jumps go about 25 studs and 14 high at 0.55, so space gaps for that. Bots feel it too. |
| `Danger` (attribute, not a tag) | floor part | `true` while it's about to hurt | Bots treat the floor as a gap while it's set. Set it only while players can see the danger too (Jungle Jump sets it while a spike tile glows). |
| `Sticky` | floor part | `SpeedFactor` (0.45) | Slows running while you stand on it (and in the air after leaving it). Bots are slowed too. |
| `Conveyor` | belt part | `Speed` (12) | Moves along the part's LookVector (front face). Anchored. |
| `Spinner` | part, or model with PrimaryPart | `Speed` (1.2 rad/s), `Axis` (`"Y"`) | Must be **unanchored**; model parts welded to PrimaryPart. Spins around its own centre. |
| `MovingPlatform` | part, or model with PrimaryPart | `Axis` (`"X"`), `Travel` (24), `Period` (5), `Phase` (0..1) | Must be **unanchored**. Moves back and forth around where it was placed. |
| `Swinger` | arm part, or model with PrimaryPart (the arm) | `Amplitude` (60 degrees), `Period` (3 s), `Phase` (0..1), `Axis` (`"X"`) | Must be **unanchored**. Swings like a pendulum around the TOP centre of the arm, around the arm's local `Axis`. Weld the head to the arm and tag the head `Knockback`. |
| `Tilter` | platform part, or model with PrimaryPart | `Amplitude` (14 degrees), `Period` (4 s), `Phase` (0..1), `Axis` (`"X"`) | Must be **unanchored**. Rocks either side of level around its CENTRE. `Axis` `"X"` dips front and back; `"Z"` rolls side to side. |
| `PaintTile` | floor tile | - | Team mode: running over it paints it your team's colour. Anchored. |
| `Knockback` | obstacle part | `Force` (60), `Up` (22) | Knocks players away on touch; combine with Spinner for sweepers. |
| `Hazard` | lava/slime/kill floor | - | Touching it counts as a fall: back to your checkpoint (survival modes may eliminate instead). |
| `Checkpoint` | invisible strip or pad | `Order` (0) | Saves your respawn point. Higher Order = further along; you never go back. |
| `Finish` | invisible volume | - | Race mode: entering it qualifies you. |
| `Crumble` | floor tile | `Delay` (0.55 s), `Respawn` (0 = never) | Drops away shortly after a player stands on it. In the round arena, only after GO. |
| `BreakableDoor` | door part (anchored) | - | Bursts open when a player runs into it. Untagged doors that look the same stay solid. |
| `Teleporter` | pad | `Destination` (Vector3), `SetCheckpoint` (bool) | Lobby/practice only; ignored while you are in a round. |

Ready-made pieces: `src/server/Util/Obstacles.luau` builds sweepers, hammers (with gantry), spinning discs, moving walls, bounce pads, bumpers, checkpoint strips, finish arches and hazard floors. `Maps/SpinCity.luau` shows them all in use.

Rules of thumb
- Keep hazards warm colours (orange, pink, neon), safe floors cool/light.
- Leave room: 12+ studs wide paths for crowds of 24.
- Use simple collision (boxes, cylinders); detailed meshes should have `CollisionFidelity = Box` or `Hull`.
- Never copy Fall Guys layouts. Original obstacles only.
- Moving parts (spinners, swingers, moving platforms) must never sweep into each other or into anchored parts, or they jam. Leave a gap of at least 1 stud around each sweep circle.

## Adding a map (code-built)
1. Copy `src/server/Maps/WarmUpDash.luau` to `src/server/Maps/MyMap.luau`.
2. Change the table at the bottom: `id` (unique), `displayName`, `mode` (a file name in `src/server/GameModes`), `description`, `rounds` / `final`, `minPlayers`, `timeLimit`.
3. In `build(model, origin)`, build everything relative to `origin`, players running toward +Z. Include:
   - `Build.spawnGrid(model, startCenter, Vector3.zAxis, 24, 5)` (a folder named `Spawns`),
   - what the mode needs (Race: at least one `Finish` zone),
   - a `Hazard` floor below the course so falls reset quickly, and `Checkpoint` strips along the way.
4. Nothing else to register: `MapRegistry` finds every module in `Maps/`.
5. Optional extras in the definition table:
   - `fallEliminates = true` (Race): a fall knocks you out instead of respawning.
   - `start = function(loaded, ctx) ... return { update = function(dt) end, cleanup = function() end } end`: runs at GO for behaviour that changes during the round (see `SlimeEscape.luau`, `JumpFrenzy.luau`). `loaded.model` is the built map, `loaded.origin` its origin.
   - Crown maps (`mode = "Crown"`): a Model named `CrownZone` with a PrimaryPart whose parts don't collide, touch or block raycasts, plus `crownSpots` (list of `{ x, y, z }`, y = ground top), and optionally `crownRadius`, `crownMoveEvery`, `crownGoal`. Give zone parts a `BaseTransparency` attribute so they can flash before a hop. Build the zone with `Util/CrownZone.luau` (`CrownZone.build(model, origin + firstSpot, radius, colour)`). See `CrownRush.luau` and `CrownCarousel.luau`.
   - Team maps (`mode = "Team"`): by default teams paint `PaintTile` tiles. Set `teamObjective = "collect"` to have teams grab pick-ups instead; then give `collectSpots`, and optionally `collectAtOnce`, `collectRespawn`, `collectColor` and `collectName`. See `ColorClash.luau` (paint) and `FireflyField.luau` (collect). Team maps are never finals and need `minPlayers >= 4`.
   - Collection maps (`mode = "Collect"`): `collectSpots` (list of `{ x, y, z }`, y = ground top), and optionally `collectGoal` (8), `collectAtOnce` (10), `collectRespawn` (2 s), `collectColor`, `collectName`. If parts of the arena are joined only by bridges, give `botVia(fromLocal, toLocal)` returning a waypoint so bots don't walk off edges. See `StarCatcher.luau`.
   - Pad Grab maps (`mode = "Pads"`): `padSpots` (list of `{ x, y, z }`, y = floor top; give at least 24, the most players a round holds), and optionally `padSize` (7), `padCut` (0.25 of players miss out per call), `padRoam` (`{ 5, 8 }` s), `padGrab` (5 s). The mode builds the pads; keep the floor under them flat. Give a `botArea`. Can be a final. See `PartyPlaza.luau`.
   - Freeze Tag maps (`mode = "Freeze"`): a walled arena (falls respawn you), `rounds = true`, `final = false`, `minPlayers >= 3`, a `timeLimit` (about 75 s), a `botArea` circle, and optionally `freezeShare` (0.2), `freezeRange` (4), `thawRange` (5), `thawTime` (2). Give things to run round. See `SnowdriftYard.luau`.
   - A race with a watcher light: run the cycle in the map's `start()` with `StatueLogic`, write the phase to a part's `Light` attribute, and name that part in `botLight` so bots obey it. See `MidnightMuseum.luau`.
   - Arenas made of islands (any wander-style mode): set `botHopGaps = true` so bots jump gaps instead of turning back at them. Keep the gaps under about 6 studs. See `LilyLagoon.luau`.
   - Hot Bomb maps (`mode = "Bomb"`): a walled arena (falls respawn you, bomb and all), `rounds = true`, `final = false`, `minPlayers >= 4`, a `timeLimit` (the fuse, about 60 s) and a `botArea` circle. See `BombBowl.luau`.
   - Survival maps (`mode = "Survival"`) need no `Finish`; give them a `Hazard` floor or let players fall into the void. `Build.spawnRing` places spawns round an arena.

## Adding a map built in Studio
1. Build it as a Model named exactly like its `id`. Put the model's pivot at the centre of the start area, at floor height.
2. Inside it: a Folder `Spawns` with spawn parts, tagged parts as above.
3. Put the Model in `ServerStorage.Maps` (create the folder; with Rojo, save it as `.rbxm` under a folder mapped there).
4. Add `src/server/Maps/MyMap.luau` returning the definition table **without** a `build` function. The loader clones the model to the arena.
