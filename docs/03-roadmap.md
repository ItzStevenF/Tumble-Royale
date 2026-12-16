# Roadmap and status

Status words: **Not started**, **Written** (code exists, passes lint/format/unit tests/place build, NOT tested in Studio), **Studio-tested** (checklist in `06-testing.md` passed), **Done** (tested and polished).

Latest phase written: **Phase 3**

| Phase | Scope | Status |
|------|-------|--------|
| 1 | Architecture, movement, camera, test arena | Written, not Studio-tested |
| 2 | Lobby, round management, qualification | Written, not Studio-tested |
| 3 | First playable course (Spin City) | Written, not Studio-tested |
| 4 | Last Tile, Slime Escape, Door Disaster, Jump Frenzy, map rotation | Not started |
| 5 | Spectator mode, elimination, championship | Not started |
| 6 | Menus and UI | Not started |
| 7 | Customization and persistent progression | Not started |
| 8 | AI contestants, advanced matchmaking | Not started |
| 9 | More maps, modes, cosmetics | Not started |
| 10 | Optimization, security, release prep | Not started |

## Phase 1 contents
- Rojo project, toolchain pinned (rokit), lint/format/test scripts.
- Movement: speed ramp, jump with coyote time + buffer, dive, belly slide, stumble with mash-to-recover, grace period, hard-landing stagger, knockback API, wind drift API, bounce launch API.
- Surfaces: Slippery, Bouncy, WindZone, Conveyor, Spinner, MovingPlatform, Knockback, Hazard.
- Camera: default camera plus zoom range, raised focus, speed FOV, dive FOV kick, shake.
- Input: dive on keyboard, gamepad and touch button.
- Server: gravity/collision groups, character setup, fall-off check, speed logging.
- Test arena built in code with a station for every surface.
- Debug HUD (F3).

## Phase 2 contents
- Lobby built in code (spawn, champion podium, bounce pads, practice pad to the test arena).
- Match loop (`MatchService`): waits for players (1 in Studio, 2 live), intermission countdown, then rounds until a champion, then back to the lobby.
- Round plan from `MatchRules`: 24 > 16 > 10 > 5 > 1, scaled to any player count; adapts when players leave.
- Map rotation (`MapRotation`) and loader (`MapLoader`); maps are modules in `src/server/Maps`.
- Game mode interface (`GameModes/init.luau`) and the Race mode.
- Checkpoints and fall handling (`RespawnService`): falling or touching a hazard returns you to your last checkpoint; rounds can override this.
- Freeze during intro/countdown; late joiners wait; leavers are dropped.
- Match HUD: banner, timer, qualified counter, intro card, 3-2-1-GO, QUALIFIED / ELIMINATED / CHAMPION, feed.
- First race map: Warm-Up Dash.
- Tests: round rules and map rotation unit tests; place check now verifies `require` paths.

## Phase 3 contents
- Spin City race map (`Maps/SpinCity.luau`): Turnstile Alley sweepers, a three-way route split (Belt Lane with sliding walls, Saucer Hop spinning discs, Sky Bridge shortcut off a bounce pad), Hammer Row with three pendulum hammers and a Tightrope side path, the Turntable with riding bumpers, a final conveyor, and a ramp to the finish. Three checkpoints.
- New surface tag `Swinger` (pendulum hammers and logs) driven by a servo hinge in `SurfaceService`.
- `Util/Obstacles.luau`: reusable obstacle pieces (sweeper, hammer, spinning disc, moving wall, bounce pad, bumper, checkpoint strip, finish arch, hazard floor) for every later map.
- Spin City is in the rotation for regular rounds and finals (weight 2), next to Warm-Up Dash.

## Upcoming (in order)
Phase 4 next. See each phase's section in `06-testing.md` for what must be verified.
