# Roadmap and status

Status words: **Not started**, **Written** (code exists, passes lint/format/unit tests/place build, NOT tested in Studio), **Studio-tested** (checklist in `06-testing.md` passed), **Done** (tested and polished).

Latest phase written: **Phase 1**

| Phase | Scope | Status |
|------|-------|--------|
| 1 | Architecture, movement, camera, test arena | Written, not Studio-tested |
| 2 | Lobby, round management, qualification | Not started |
| 3 | First playable course (Spin City) | Not started |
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

## Upcoming (in order)
Phase 2 next. See each phase's section in `06-testing.md` for what must be verified.
