# Testing

## Automated checks (run before every commit)
```bash
rojo build -o build/TumbleRoyale.rbxl
selene src
stylua --check src
lune run tests/run
lune run tests/check-place
```
These prove the code builds, is formatted, lints cleanly, compiles, and that the pure logic behaves. They do NOT prove gameplay works. Only Studio does.

## Setting up a Studio test (Mac)
1. In Terminal, in the repo folder: `rokit install` (first time), then `rojo serve`.
2. In Roblox Studio: install the Rojo plugin once (Toolbox > Plugins > search "Rojo" by rojo-rbx, or `rojo plugin install`).
3. File > New > Baseplate. Delete the `Baseplate` part and the default `SpawnLocation` in Workspace.
4. Plugins tab > Rojo > Connect (localhost:34872).
5. Press **Play** for solo tests. For multiplayer: Test tab > Clients and Servers > 2 players > Start.
6. Mobile: Test tab > Device emulator (pick a phone) while playing. Gamepad: plug in a controller.
7. The debug overlay (top left) shows state, speed and the part you stand on. F3 toggles it.

Alternative without Rojo serve: `rojo build -o build/TumbleRoyale.rbxl` and open that file in Studio.

## Results log
Add a line per session: date, who, phase, platform, pass/fail notes.

| Date | Tester | Phase | Platform | Result |
|------|--------|-------|----------|--------|
| - | - | - | - | No Studio sessions yet |

---

## Phase 1 checklist (movement, camera, surfaces)
Status: **written and build-checked, NOT yet tested in Studio.**

Start: you spawn on a lilac pad facing a runway with signs. Output window shows `[TumbleRoyale] Server started` and `[TumbleRoyale] Client started` with no red errors.

Movement
- [ ] Running starts at ~15 and reaches ~23 speed after holding forward ~0.35 s (debug HUD "Speed").
- [ ] Jump steps: 3 and 5 studs reachable with a jump, 7 needs... (note what happens; tune JumpHeight if wrong).
- [ ] Walking off a ledge and pressing jump right after still jumps (coyote time).
- [ ] Pressing jump just before landing jumps again on landing (buffer).
- [ ] Dive (Ctrl / E / gamepad X / touch DIVE): lunges forward, body tilts, lands into a short slide, gets up. State goes Diving > Sliding > Recovering > Normal.
- [ ] Only one dive per jump. Can't spam dive on the ground (short cooldown).
- [ ] Gaps: 8 and 12 jumpable, 18 needs a running jump + dive. Falling into the lava respawns you.
- [ ] Never stuck lying down. Never launched into the sky by a dive.

Surfaces
- [ ] Ice: you slide and turn slowly; stopping takes a while.
- [ ] Conveyors: left one speeds you forward, right one pushes you back.
- [ ] Wind tunnel: pushes you left, noticeably but you can fight it.
- [ ] Bounce pads launch you; the right pad (strongest) reaches the high ledge.
- [ ] Sweeper bar spins smoothly (no jitter), knocks you over if it hits, you can jump over it. Mashing jump gets you up sooner.
- [ ] Bumpers knock you away. After getting up you can't be knocked down again for ~0.6 s.
- [ ] Moving platforms carry you as they move (you don't slide off); lava below respawns you.

Camera
- [ ] Starts a bit zoomed out; zoom range feels right; camera looks slightly above you.
- [ ] FOV widens a little at full speed and kicks on dive; small shake on knockdown.

Platforms
- [ ] Phone emulator: thumbstick, jump and DIVE buttons all work and don't overlap badly.
- [ ] Gamepad: left stick, A jump, X dive, right stick camera.
- [ ] 2 players (Clients and Servers): players bump each other lightly; each sees the other dive/fall; spinner and platforms look the same on both.
- [ ] Output shows no `[MovementValidator]` warnings during normal play (bounce pads may cause one; note it).

Record tuning changes in `07-design-decisions.md`.
