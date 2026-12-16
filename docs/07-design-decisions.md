# Design decisions

Newest first. Each: decision, why, alternatives.

## 2026-12-16: Humanoid-based movement, not ControllerManager / CCL
- **Decision:** Keep the standard Humanoid and add custom states on top (Physics state for dive/stumble).
- **Why:** Works on every platform with Roblox's own touch/gamepad controls, default death/respawn, `Died`, animations and seats/teleports all keep working. The Character Controller Library is a Studio beta that needs manual toggles; using raw `ControllerManager` breaks `Humanoid.Died`, default animations and `MoveTo` (devforum reports).
- **Revisit:** if CCL leaves beta and we need features the Humanoid can't give (true momentum on all floors).

## 2026-12-16: Slippery floors via floor friction
Humanoids honour the friction of the part they stand on. Slippery parts get `Friction 0.02, FrictionWeight 100`. No per-frame scripting.

## 2026-12-16: Moving obstacles are physics-driven
Spinners use a HingeConstraint motor; moving platforms use AlignPosition. Tweening CFrames teleports parts, and Humanoids don't ride them. Server keeps network ownership of these parts.

## 2026-12-16: Client-side surface effects
Bounce, knockback and wind act on the local character on its owner's client for zero-latency feel. The server validates (logs) speed. Outcomes (eliminations) stay server-side.

## 2026-12-16: Default camera + feel layer
Roblox's camera already handles mouse, touch, gamepad, zoom and occlusion. We tune ranges and add FOV/shake after it each frame rather than writing a camera from scratch.

## 2026-12-16: ContextActionService for the dive button
Stable, gives a touch button for free. The newer Input Action System could replace it later; only `InputController` would change.

## 2026-12-16: Test arena built in code
So a fresh build is playable without manual Studio work and every surface type has a place to be tested.

## 2026-12-16: Offline Selene std
The build machine couldn't download Roblox's API dump, so `roblox_offline.yml` declares Roblox globals as `any`.
