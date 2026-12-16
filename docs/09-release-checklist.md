# Release checklist

How to take Tumble Royale from "written" to a public Roblox game. Nothing here has been done yet.

Steps marked **(Steven)** are the owner's to do personally: they publish under his account, accept Roblox's terms, answer questionnaires about the game, or spend money. Claude Code can prepare everything around them but must not do them.

## 1. Before anything is published
- [ ] Automated checks pass (see `06-testing.md`): `stylua --check src tests`, `selene src tests`, `lune run tests/run`, `rojo build -o build/TumbleRoyale.rbxl`, `lune run tests/check-place`.
- [ ] Every phase checklist in `06-testing.md` has been run in Studio and its result written in the results log. Fix what fails first.
- [ ] A multiplayer test with at least 2 real clients (Test tab > Clients and Servers) and a full match with bots filling to 24.
- [ ] Phone and tablet emulators: menus fit, the dive button is reachable, text is readable.
- [ ] `05-known-issues.md` read through; anything marked as a blocker is fixed.
- [ ] Movement check thresholds tuned (Phase 10 checklist): no rubber-banding in normal play, including bounce pads, wind and conveyors.

## 2. Config for a live release
In `src/shared/Config.luau`:
- [ ] `Config.Release.Version`: bump it (for example `1.0.0`). The main menu shows it, so you can tell which build a player has.
- [ ] `Config.Release.DebugHudInLive = false` (the F3 overlay stays Studio-only).
- [ ] `Config.Match.RequireReady = true` (players press PLAY).
- [ ] `Config.Validation.Enforce = true`. Leave `KickStrikes = 0` until real-player logs show no false strikes; only then consider a small number like 6.
- [ ] `Config.Data.StoreName`: do **not** change it after launch. A new name starts everyone's progress from zero.

## 3. Publish the place (Steven)
- [ ] **(Steven)** In Studio, File > Publish to Roblox, as a new experience under his account (or a group he owns).
- [ ] **(Steven)** Experience settings: name "Tumble Royale", description, genre. Keep it private while testing.
- [ ] **(Steven)** Max players per server: 24 matches `Config.Match.MaxContestants`. A little higher (for example 26) is fine; extra players wait in the lobby for the next match.
- [ ] **(Steven)** Security: enable Studio Access to API Services (needed to test saving in Studio). The live game saves without it.
- [ ] **(Steven)** Private servers: allow them if friends should be able to start their own matches (the FRIENDS panel and bot settings are built for this). Setting a price is his decision.
- [ ] **(Steven)** Answer Roblox's experience maturity / content questionnaire honestly. The game has cartoon knockouts; it has no blood, no gambling and no chat features of its own beyond Roblox's chat.
- [ ] **(Steven)** Any terms or agreements Roblox shows while publishing.

## 4. Store page (Steven, with help)
- [ ] Icon (512 x 512) and at least 3 thumbnails (1920 x 1080). Take screenshots in Studio of Spin City, Color Clash and the final; use original art only.
- [ ] **(Steven)** Upload them on the experience's page.
- [ ] Short description that names the modes (race, survival, team) and the crown.

## 5. Sounds and art still missing
- [ ] No sounds are in the game yet (see `05-known-issues.md`, Phase 5). Original sounds need to be made and uploaded by **(Steven)**; then their asset ids go in the code.
- [ ] Confetti and trail textures use Roblox defaults; replace with uploaded originals if wanted.

## 6. Soft launch
- [ ] Make the game public only to friends or a group first. Watch the server output (Creator Hub > experience > analytics / error report) for `[MovementValidator]` strikes, `[PerfService]` low-FPS warnings and script errors.
- [ ] Compare a few matches: do people finish, qualify and win the crown? Are rounds too long or too short?
- [ ] Fix, bump the version, republish **(Steven)**.

## 7. Each later update
- [ ] Automated checks, then the checklist for whatever changed.
- [ ] Bump `Config.Release.Version`.
- [ ] Never rename or reuse a cosmetic id or a saved field (see `CLAUDE.md`).
- [ ] **(Steven)** Publish.
