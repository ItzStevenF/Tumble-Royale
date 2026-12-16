# Map building guide

Behaviour comes from **tags** and **attributes**, so builders can make maps in Studio without writing scripts.

How to tag: select a part > Properties > Tags > add the tag name exactly. Attributes: Properties > Attributes > `+`.

| Tag | Put it on | Attributes (optional) | Notes |
|-----|-----------|-----------------------|-------|
| `Slippery` | floor part or model | `Friction` (0.02), `FrictionWeight` (100) | Ice. Anchored OK. |
| `Bouncy` | pad part | `Power` (95) up speed | Triggers when standing/landing on it. |
| `WindZone` | invisible box part | `Direction` (Vector3, world), `Strength` (14) | Set CanCollide off, CanTouch off, CollisionGroup `Zones`, Transparency ~0.9. |
| `Conveyor` | belt part | `Speed` (12) | Moves along the part's LookVector (front face). Anchored. |
| `Spinner` | part, or model with PrimaryPart | `Speed` (1.2 rad/s), `Axis` (`"Y"`) | Must be **unanchored**; model parts welded to PrimaryPart. Spins around its own centre. |
| `MovingPlatform` | part, or model with PrimaryPart | `Axis` (`"X"`), `Travel` (24), `Period` (5), `Phase` (0..1) | Must be **unanchored**. Moves back and forth around where it was placed. |
| `Knockback` | obstacle part | `Force` (60), `Up` (22) | Knocks players away on touch; combine with Spinner for sweepers. |
| `Hazard` | lava/slime/kill floor | - | Touching it kills (Phase 2: eliminates). |

Rules of thumb
- Keep hazards warm colours (orange, pink, neon), safe floors cool/light.
- Leave room: 12+ studs wide paths for crowds of 24.
- Use simple collision (boxes, cylinders); detailed meshes should have `CollisionFidelity = Box` or `Hull`.
- Never copy Fall Guys layouts. Original obstacles only.
