# Tumble Royale: step-by-step guide for Claude Code

This guide splits the rest of the work into small steps. Each step is one Claude Code prompt. Do one step, test it, commit it, then stop.

The code for all ten phases and 63 maps is already written and passes the automated checks, but **none of it has run in Roblox Studio yet**. So most steps below are "make it work in Studio" steps: Claude Code prepares, Steven plays in Studio and reports, Claude Code fixes what he reports.

---

## Part A. How to use this guide

### For Steven: what to paste into Claude Code

The very first time, the guide is still on its own branch, so paste this instead:

```
Merge the branch claude/step-by-step-guide into main and push main. Then read docs/00-step-by-step-guide.md (Part A and Part B) and do Step 0.1 only. Stop when it says stop.
```

After that, open Claude Code in the repo folder and paste one line per step:

```
Read docs/00-step-by-step-guide.md (Part A and Part B) and do Step 2.2 only. Stop when it says stop.
```

When Claude Code asks you to test, play in Studio and reply with a report like this:

```
Step 2.2 result
PASS: (lines that worked)
FAIL: (checklist line) - what happened instead
Red errors in Output: (copy and paste them)
Feel: (too fast, too slow, too hard, confusing...)
```

You can drag a screenshot into the Claude Code window too. When a step passes, paste the next step's line. If a step fails, stay on it until it passes. Start a fresh Claude Code chat every few steps (or use `/clear`) so it doesn't get muddled.

### For Claude Code: rules for every step

1. **Do only the step you were given.** Don't start the next step, don't "improve" other files, don't add features. If you notice another problem, write it in `docs/05-known-issues.md` and carry on.
2. **Read first.** Read `CLAUDE.md`, Part B of this guide, and the files the step lists before you change anything.
3. **You can't see or click Studio.** Steven runs Studio. Your job is to prepare the code, tell him exactly what to click and what he should see, then wait for his report. Never mark something as tested unless Steven reported it passing.
4. **Small changes.** Fix only what his report says is broken. One round of fixes per report. If a fix needs a big redesign, explain the choice to Steven in plain words and wait for his answer.
5. **Tuning numbers go in `src/shared/Config.luau`** (or at the top of the map file for map-only numbers), never scattered through systems.
6. **Automated checks before every commit**, from the repo folder:
   ```bash
   rojo build -o build/TumbleRoyale.rbxl
   selene src
   stylua --check src
   lune run tests/run
   lune run tests/check-place
   ```
   If `stylua --check` fails, run `stylua src` and check again.
7. **Record the result.** In `docs/06-testing.md`: tick the checklist lines Steven confirmed, and add a row to the Results log (date, Steven, step number, Studio on Mac, pass/fail notes). If the step tuned a number, add one line to `docs/07-design-decisions.md` saying what changed and why.
8. **Test switches back off.** If you set anything in `Config.Testing` for the test, set it back to the defaults before committing.
9. **Commit**, with the message `Step X.Y: short description`, then push to the current branch.
10. **Stop.** Say in two or three sentences what passed, what you changed, and which step comes next. Wait for Steven.

### Words used in this guide

| Word | Meaning |
|------|---------|
| Play | Studio's Play button: one player (you) plus the server, on one machine |
| Clients and Servers | Studio's Test tab > Clients and Servers: opens a server window and N player windows, for multiplayer tests |
| Output | Studio's Output window (View > Output). Red lines are errors |
| Rojo | Tool that copies the code from the repo folder into Studio while `rojo serve` is running |
| Contestant | A player or a bot in a match |
| Bot | AI contestant that fills empty spots |

### Progress tracker

Claude Code ticks a box here when a step is committed.

| Stage | Steps | Done |
|------|-------|------|
| 0. Setup | 0.1 - 0.3 | [ ] |
| 1. Movement | 1.1 - 1.5 | [ ] |
| 2. One round of one map | 2.1 - 2.5 | [ ] |
| 3. Spin City | 3.1 | [ ] |
| 4. The first four maps and rotation | 4.1 - 4.5 | [ ] |
| 5. Spectating and the champion | 5.1 - 5.2 | [ ] |
| 6. Menus and UI | 6.1 - 6.3 | [ ] |
| 7. Saved progress, shop, challenges | 7.1 - 7.5 | [ ] |
| 8. Bots and matchmaking | 8.1 - 8.4 | [ ] |
| 9. Team mode and Phase 9 maps | 9.1 - 9.4 | [ ] |
| 10. Cheat checks and performance | 10.1 - 10.2 | [ ] |
| 11. The five newer modes | 11.1 - 11.5 | [ ] |
| 12. Every remaining map | 12.1 - 12.43 | [ ] |
| 13. Full matches | 13.1 - 13.4 | [ ] |
| 14. Release prep | 14.1 - 14.4 | [ ] |
| 15. After release (bigger work) | 15.1 - 15.4 | [ ] |

---

## Part B. How the game works, start to finish

This is the reference. Every step assumes Claude Code has read it.

### B1. The game in one paragraph

Up to 24 contestants (players, topped up with bots) play several rounds in a row. Each round is a random map with its own rules. After each round only some contestants move on. The last round is the final, and its one winner is the champion and gets a crown. A match lasts about 8 to 12 minutes, then everyone is back in the lobby with XP and coins.

### B2. Where things live

| Folder | Ends up in Studio as | Runs on |
|-------|----------------------|---------|
| `src/shared/` | `ReplicatedStorage.Shared` | server and players |
| `src/server/` | `ServerScriptService.Server` | server |
| `src/client/` | `StarterPlayer.StarterPlayerScripts.Client` | each player |
| `src/first/` | `ReplicatedFirst` (loading screen) | each player, first |
| `tests/` | not in the game | Lune on the Mac |
| `docs/` | not in the game | reading |

Key files:

| File | Job |
|------|-----|
| `src/shared/Config.luau` | Every tuning number |
| `src/shared/Tags.luau` | Names of the CollectionService tags that give parts behaviour |
| `src/shared/MatchRules.luau` | How many qualify each round |
| `src/shared/MapRotation.luau` | Which map comes next |
| `src/server/init.server.luau` | Starts every service in order |
| `src/server/Services/MatchService.luau` | The match loop |
| `src/server/Match/MapLoader.luau`, `MapRegistry.luau` | Builds a map, lists all maps |
| `src/server/GameModes/*.luau` | Rules of each round type |
| `src/server/Maps/*.luau` | One file per map |
| `src/server/Match/Contestants.luau` | Lists players and bots together |
| `src/client/init.client.luau` | Starts every client controller |
| `src/client/Controllers/MovementController.luau` | Run, jump, dive, stumble |

### B3. Start-up order

Server (`src/server/init.server.luau`): create the remotes, then `init()` every service, then `start()` each one, in this order: WorldService, CharacterService, RespawnService, SurfaceService, BreakablesService, MovementValidator, LobbyBuilder, TestArenaBuilder, CelebrationService, SpectateService, ReadyService, DataService, AppearanceService, InventoryService, LeaderboardService, MatchmakingService, BotService, MatchService, ProgressionService, plus the rest listed there. Output then shows `[TumbleRoyale] Server started`.

Player: the loading screen (`src/first/LoadingScreen.client.luau`) shows until the game and the character are loaded, then `src/client/init.client.luau` starts the controllers. Output shows `[TumbleRoyale] Client started`.

### B4. What a player sees, in order

1. **Loading screen**: logo, hopping blobs, tips.
2. **Lobby** (built in code at (0, 0, -240)): round purple floor, TUMBLE ROYALE sign, champion podium, bounce pads, a green PRACTICE COURSE pad that sends you to the test arena (built at the origin).
3. **Main menu** opens on join (M or the MENU button reopens it): PLAY, CUSTOMIZE, SHOP, CHALLENGES, LEADERBOARDS, SETTINGS, HOW TO PLAY, FRIENDS. The profile badge shows level, XP, coins, crowns.
4. **PLAY** puts you in the queue (the `Ready` attribute). Only ready players are picked. You stay queued between matches until you leave the queue.
5. **Intermission**: once enough players are ready, a lobby countdown runs (20 s, 6 s when the lobby is full). In Studio one player is enough; live it is 2, or 1 when bots are on.
6. **Bots fill** the empty spots up to 16 contestants (Config.Bots.FillTo).
7. **Rounds** (B5) until a champion.
8. **Champion moment**: the winner stands on the podium with a gold crown, confetti, every camera turns to them.
9. **Back in the lobby**: results card (your place, rounds survived, +XP, +coins, LEVEL UP), KEEP PLAYING or TAKE A BREAK.

### B5. One match, step by step (MatchService)

```
Lobby -> Intermission -> for each round in the plan:
    pick map -> build map -> put contestants on spawns, frozen
    Intro (5 s: map name + objective) -> Countdown (3, 2, 1, GO)
    Playing (the mode runs, timer counts down) -> Results (6 s)
-> Champion (9 s) -> Lobby (rewards paid)
```

- **Round plan** (`MatchRules.plan`): ratios 16/24, 10/16, 5/10, then a final once 3 or fewer are left.

  | Contestants | Rounds |
  |------------|--------|
  | 24 | 24 > 16 > 10 > 5 > final 5 > 1 |
  | 16 (1 player + bots) | 16 > 11 > 7 > 4 > final 4 > 1 |
  | 12 | 12 > 8 > 5 > 3 > final 3 > 1 |
  | 6 | 6 > 4 > 3 > final 3 > 1 |
  | 4 | 4 > 3 > final 3 > 1 |
  | 2 | final 2 > 1 |
  | 1 (Studio, bots off) | 2 rounds where you just finish; the second is the final |

  If people leave, `MatchRules.targetFor` adjusts the target but always knocks out at least one.
- **Map pick** (`MapRotation.pick`): only enabled maps that allow this player count and this kind of round (`rounds` for normal rounds, `final` for the final). Skips the last 3 maps played, prefers a different mode than last round, then picks by `weight`.
- **Map build** (`MapLoader`): the map's `build()` makes it in `workspace.Arena` at (800, 0, 0). Its optional `start()` hook runs map behaviour (rising slime, cracks, wind) during the round.
- **Frozen** during intro and countdown: the server anchors the root part and the client zeroes walk and jump. Nothing on a map (crumble tiles, doors) reacts before GO.
- **State for clients** is published as attributes on `ReplicatedStorage.MatchState` (names in `Shared/MatchState.luau`) plus attributes on each contestant: `MatchStatus`, `Frozen`, `FinishPlace`, `MatchPlace`, `MatchSize`. One-off moments go through the `MatchEvent` remote (Qualified, Eliminated, Champion, RoundOver, ExtraFinal). A player who joins mid-match waits in the lobby.
- **Knocked out** players go to the lobby and can spectate (B8).
- **Finals need one winner.** If several are still in when a final ends, they replay it, up to 2 extra times (`Config.Match.MaxExtraFinals`); after that the first listed wins.

### B6. Falling, hazards and checkpoints

Every fall (into the void or onto a hazard) goes through `CharacterService.reportFall`. `RespawnService` asks the round's mode first (`onFall`: survival knocks you out). Otherwise you go back to your last `Checkpoint`, otherwise a normal respawn. Anything that moves a character on the server must use `RespawnService.teleport` (or call `MovementValidator.expectMove` first), or the cheat check pulls the player back.

### B7. The eight round types

Each mode is a module in `src/server/GameModes/` with the same interface (documented at the top of `GameModes/init.luau`): `start`, `update(dt)`, `isOver`, `onPlayerRemoved`, `onFall`, `getResults`, `cleanup`, optional `timeUp`.

| Mode | How you qualify | Falls | When time runs out | Maps |
|------|-----------------|-------|--------------------|------|
| Race | First N through the `Finish` volume | Back to checkpoint (or out, if the map sets `fallEliminates`) | Everyone who hasn't finished is out | 21 |
| Survival | Still standing when only N are left | Out | Everyone still standing qualifies | 10 |
| Team | Your team isn't last (paint the most `PaintTile` floor, or grab the most pick-ups when `teamObjective = "collect"`) | Back to checkpoint | The last team is out | 6 |
| Crown | Stand in the moving gold circle until your crown time reaches the goal (half speed if more than 4 are in it) | Respawn | The rest qualify by most crown time; zero never qualifies | 6 |
| Hot Bomb | Don't hold a bomb at the end. Touching someone passes it | Respawn | Bomb holders are out (harmless explosion) | 5 |
| Collection | Grab glowing stars until you reach the goal | Respawn, keep your stars | The rest qualify by most stars; zero never qualifies | 6 |
| Pad Grab | Pads roam, then fewer than players light up; stand on one (it turns gold). No pad = out. Repeats until N are left | Respawn | Everyone left qualifies | 5 |
| Freeze Tag | A few Frosters freeze Runners on touch; a Runner next to a frozen Runner thaws them in 2 s | Respawn, still frozen if you were | Frosters win if every Runner is frozen, otherwise the free Runners qualify | 4 |

Team, Hot Bomb and Freeze Tag are never the final and need 3 or 4+ contestants. Every map, its mode, whether it can be the final, its minimum players and time limit is in `docs/10-map-list.md`.

### B8. Spectating and placement

Knocked-out players start watching someone still in the round after 3 s; lobby players get WATCH MATCH. Arrows, Q/E or L1/R1 switch; STOP or B returns. The server streams the arena around whoever you watch. Everyone gets a place (`MatchPlace` of `MatchSize`): knocked out mid-round in the order you dropped, knocked out at round end shares a place, champion is 1st. ELIMINATED says "You placed 7th of 12".

### B9. Movement and map pieces

- Movement runs on the player's own machine (`MovementController`, state machine in `Shared/MovementStateMachine.luau`): run speed ramps 15 to 23, jump 7.6 studs high with coyote time and jump buffer, one dive per jump, belly slide, stumble when hit hard (mash jump to get up sooner), 0.6 s grace after getting up, a short stagger after very hard landings.
- The server checks the result (`MovementValidator`): teleports and impossible speeds are pulled back.
- Map behaviour comes from **tags** on parts, never per-map scripts. Tags (full list in `src/shared/Tags.luau` and `docs/08-map-building-guide.md`): Slippery, Bouncy, WindZone, Conveyor, Spinner, MovingPlatform, Swinger, Tilter, Knockback, Hazard, Crumble, BreakableDoor, Checkpoint, Finish, PaintTile, LowGravity, Sticky.
- Reusable obstacle pieces (sweepers, hammers, discs, bumpers, finish arch) are in `src/server/Util/Obstacles.luau`.

### B10. Saved progress, shop and rewards

- Only `Services/DataService.luau` touches DataStores; everyone else calls `DataService.get` / `DataService.update`. One record per player, session-locked, autosaved every 2 minutes and on leave. If saving isn't possible (Studio without API access) you play with fresh data and the HUD says "Progress not saved this session".
- Rewards per match (`Shared/Progression.luau`): play 20 XP + 5 coins, each round qualified 30 XP + 10 coins, reach the final 40 XP + 15 coins, win 200 XP + 100 coins, plus 2 XP per player you placed above (max 50). Level N to N+1 needs 100 + 25 x (N - 1) XP, max level 100.
- Shop and Customize: 48 cosmetic items (body colour, accent colour, hats, trails, victory bursts), some in themed sets. Buying and equipping go through one RemoteFunction (`ProfileRequest`), checked by `InventoryService`. Cosmetic ids are saved: never rename or reuse one.
- Challenges: 3 daily and 2 weekly, the same on every server. Leaderboards: all-time crowns (top 10) and this server.

### B11. Bots

Bots (`src/server/Bots/`) look like players to the match code. They steer with `Humanoid:Move` and jump like a player, see the course with raycasts, and never read hidden map data. Each has a skill level. Race maps give them a `botRoute`, arena maps a `botArea`. They earn and save nothing and are removed after the match. On a private server the owner chooses OFF / 8 / 12 / 16 / 24 contestants in the FRIENDS panel (in Studio everyone counts as the owner).

### B12. Where to look when something breaks

| Symptom | Look in |
|--------|---------|
| Nothing starts, red errors at once | `src/server/init.server.luau`, `src/client/init.client.luau`, the service named in the error |
| Movement feels wrong | `Config.Movement`, `Controllers/MovementController.luau` |
| A tagged part does nothing | `Services/SurfaceService.luau`, `Controllers/SurfaceEffects.luau`, the tag name in `Shared/Tags.luau` |
| Player snaps back | `Services/MovementValidator.luau`, `Config.Validation` |
| Match never starts | `Services/MatchService.luau` (waiting loop), `Services/ReadyService.luau`, `Services/MatchmakingService.luau` |
| Wrong number qualify | `Shared/MatchRules.luau`, the mode in `GameModes/` |
| A map looks broken | `src/server/Maps/<Map>.luau`, `Util/Obstacles.luau`, `Util/Build.luau` |
| HUD wrong | `Controllers/MatchHud.luau`, `Shared/MatchState.luau` |
| Menus | `Controllers/MenuController.luau`, `Ui/Panels/` |
| Data, coins, shop | `Services/DataService.luau`, `InventoryService.luau`, `ProgressionService.luau` |
| Bots stuck or silly | `Bots/BotBrain.luau`, `Bots/BotBody.luau`, the map's `botRoute` / `botArea` |

---

## Part C. The steps

Every step has the same parts: **Goal**, **Read first**, **Claude Code does**, **Steven does in Studio**, **Done when**. After "Done when", Claude Code always follows rules 6 to 10 in Part A (checks, record, switches off, commit, stop).

Studio setup used by every test (Steven, once per session):
1. In Terminal, in the repo folder: `rojo serve` (leave it running).
2. Studio: File > New > Baseplate. Delete `Baseplate` and `SpawnLocation` from Workspace.
3. Plugins tab > Rojo > Connect.
4. View > Output (keep it open).

When Claude Code changes code while Rojo is connected, the change copies into Studio by itself. Stop the game and press Play again to use it.

---

### Stage 0. Setup

#### Step 0.1. Install the tools and run the automated checks
- **Goal:** the guide is in main, and the Mac can build and check the game.
- **Read first:** `CLAUDE.md` (Toolchain), `rokit.toml`, `README.md`.
- **Claude Code does:** first, if `docs/00-step-by-step-guide.md` isn't in main yet, merge it: `git fetch origin`, `git checkout main`, `git pull`, `git merge origin/claude/step-by-step-guide`, `git push origin main` (Steven said yes to this merge). It only adds this guide file; if git reports a conflict, stop and tell Steven. Then check whether `rokit` is installed (`rokit --version`). If it isn't, tell Steven the one-line install command from `README.md` and wait for him to run it (installing tools on his Mac is his yes). Then run `rokit install` and the five checks from rule 6. Report each as pass or fail. If one fails, show the error and fix only that.
- **Steven does in Studio:** nothing yet. Say yes to installs if asked.
- **Done when:** the guide is in main and all five checks pass on the Mac.

#### Step 0.2. Add Studio test switches
- **Goal:** one place to set up any test, so later steps never have to edit 60 map files or change real settings.
- **Read first:** `src/shared/Config.luau` (Match, Bots), `src/server/Services/MatchService.luau` (waiting loop and map pick, around `MapRotation.pick`), `src/server/Services/MatchmakingService.luau` (`minPlayers`, `botsFor`), `src/server/Services/ReadyService.luau`, `src/shared/MapRotation.luau`.
- **Claude Code does:** add a `Config.Testing` block at the end of `Config.luau`, used **only when `RunService:IsStudio()` is true** and ignored in a live game:
  ```lua
  Config.Testing = {
      OnlyMap = nil,          -- e.g. "WarmUpDash": every round that this map fits plays it
      Bots = nil,             -- true / false overrides Config.Bots.Enabled; nil = normal
      BotFillTo = nil,        -- e.g. 4: bots top up to this many contestants; nil = normal
      SkipReady = false,      -- true: everyone in the lobby plays, no PLAY press
      IntermissionTime = nil, -- e.g. 5: shorter lobby countdown; nil = normal
      NoMatches = false,      -- true: no match ever starts (long movement sessions)
  }
  ```
  - `OnlyMap`: in `MatchService`, if the named map exists, is allowed for this round (its `rounds` / `final` flag) and fits the contestant count, use it; otherwise print a warning in Output and use the normal pick. Put the decision in a pure function in `Shared/MapRotation.luau` (for example `MapRotation.forced(maps, id, options)`) and add a test for it in `tests/MapRotation.spec.luau`.
  - `Bots` / `BotFillTo`: used by `MatchmakingService.botsFor`.
  - `SkipReady`: same effect as `Config.Match.RequireReady = false`.
  - `NoMatches`: `minPlayers()` returns a number no lobby can reach.
  - On server start, if any switch is set, print one line: `[TumbleRoyale] Studio test switches: OnlyMap=WarmUpDash Bots=false ...`.
  - Defaults (all nil / false) must leave the game exactly as before.
  - Document the block in `docs/06-testing.md` under "Setting up a Studio test", and add `Config.Testing` to the Layout notes in `CLAUDE.md` in one line.
- **Steven does in Studio:** nothing (Step 0.3 is the first launch).
- **Done when:** checks pass, the new test passes, and with all switches at their defaults nothing behaves differently.

#### Step 0.3. First launch in Studio
- **Goal:** the game boots with no red errors.
- **Read first:** `docs/06-testing.md` (Setting up a Studio test), `src/server/init.server.luau`, `src/client/init.client.luau`.
- **Claude Code does:** set `Config.Testing.NoMatches = true`. Tell Steven the Studio setup steps above, then what to look for.
- **Steven does in Studio:** press Play. Wait 20 seconds. Then open View > Script Analysis.
- **Steven reports:** whether the loading screen showed and went away, whether you stand in the lobby, every red line in Output, the first 10 warnings in Script Analysis.
- **Claude Code then:** fixes each red error, one at a time, smallest change first. Script Analysis warnings that mean a misspelled Roblox property or wrong type are real bugs: fix those. Style warnings: leave them, list them in `docs/05-known-issues.md`.
- **Done when:** Output shows `[TumbleRoyale] Server started` and `[TumbleRoyale] Client started` and no red lines, and you can walk around the lobby.

---

### Stage 1. Movement (Phase 1)

Every step in this stage: Claude Code sets `Config.Testing.NoMatches = true`. Steven presses Play, steps on the green PRACTICE COURSE pad in the lobby to reach the test arena, and presses F3 to show the debug overlay (state, speed, what you stand on). Checklist: `docs/06-testing.md`, "Phase 1 checklist". Tuning goes in `Config.Movement`.

#### Step 1.1. Running and jumping
- **Goal:** running and jumping feel good.
- **Read first:** `Config.Movement`, `Controllers/MovementController.luau`, `Shared/MovementStateMachine.luau`.
- **Steven checks:** speed starts near 15 and reaches about 23 after holding forward for a third of a second (overlay "Speed"); which jump steps (3, 5, 7 studs) you can reach; walking off a ledge and pressing jump straight after still jumps; pressing jump just before landing jumps again; gaps 8 and 12 can be jumped.
- **Claude Code then:** tunes only the numbers Steven says feel wrong, one change at a time, and says what each number does.
- **Done when:** Steven says running and jumping feel right.

#### Step 1.2. Dive, slide, stumble, get up
- **Goal:** the dive is fun and you never get stuck lying down.
- **Read first:** `Config.Movement.Dive`, `Stumble`, `Recover`, `HardLanding`; `MovementController.luau`.
- **Steven checks:** dive (Left Ctrl or E) lunges forward, tilts the body, slides, gets up; overlay state goes Diving > Sliding > Recovering > Normal; only one dive per jump; the 18-stud gap needs a running jump plus dive; never stuck lying down; never launched into the sky.
- **Done when:** all of the above pass.

#### Step 1.3. Surfaces in the test arena
- **Goal:** every map piece works on its own before it's used in maps.
- **Read first:** `Services/SurfaceService.luau`, `Controllers/SurfaceEffects.luau`, `Services/TestArenaBuilder.luau`, `Config.Surfaces`.
- **Steven checks:** each station in the test arena, in order: ice, conveyors, wind tunnel, bounce pads (strongest reaches the high ledge), sweeper bar (smooth, knocks you over, can be jumped, mashing jump gets you up), bumpers (and 0.6 s grace after getting up), moving platforms (carry you), lava (puts you back on the checkpoint).
- **Done when:** every station behaves as described in the Phase 1 checklist.

#### Step 1.4. Camera
- **Read first:** `Controllers/CameraController.luau`, `Config.Camera`.
- **Steven checks:** starts a bit zoomed out, looks slightly above you, field of view widens a little at full speed and kicks on a dive, small shake when knocked down, nothing makes you feel sick.
- **Done when:** Steven is happy with the camera.

#### Step 1.5. Phone, gamepad and two players
- **Read first:** `Controllers/InputController.luau`.
- **Steven checks:** Test tab > Device emulator, pick a phone, Play: thumbstick, jump and DIVE buttons work and don't overlap. Gamepad (if you have one): left stick, A jump, X dive, right stick camera. Then Test tab > Clients and Servers > 2 players: you bump each other lightly, each sees the other dive and fall, spinning things look the same on both. Output has no `[MovementValidator]` warnings in normal play (note any from bounce pads).
- **Done when:** all pass, or anything that can't be tested (no gamepad) is written in the Results log as "not tested".

---

### Stage 2. One round of one map (Phase 2)

This is the most important stage: the whole match loop on the simplest map. Checklist: "Phase 2 checklist". Map: Warm-Up Dash.

#### Step 2.1. Lobby and the PLAY button
- **Read first:** `Services/LobbyBuilder.luau`, `Services/ReadyService.luau`, `Controllers/MenuController.luau`.
- **Claude Code does:** set `Config.Testing.Bots = false` (everything else normal).
- **Steven checks:** lobby looks right (purple floor, sign, podium, pink bounce pads, green practice pad); the menu opens on join; the banner says "Press PLAY to join! (0/1 ready)"; pressing PLAY makes it 1/1 and the 20 s countdown starts; leaving the queue before 0 stops the countdown; M reopens the menu. (Stop the test before the match starts; Step 2.2 plays it.)
- **Done when:** lobby and PLAY work.

#### Step 2.2. One solo match on Warm-Up Dash
- **Read first:** `Services/MatchService.luau` (all), `GameModes/Race.luau`, `Maps/WarmUpDash.luau`, `Controllers/MatchHud.luau`, `Shared/MatchState.luau`.
- **Claude Code does:** set `Config.Testing.OnlyMap = "WarmUpDash"`, `Bots = false`, `IntermissionTime = 5`.
- **Steven does:** Play, press PLAY in the menu, then play.
- **Steven checks:** banner counts down; you're moved to Warm-Up Dash and can't move; WARM-UP DASH and the objective show; 3, 2, 1, GO and you can move; timer counts down from 2:00; counter shows QUALIFIED 0 / 1; hurdles, ramp, sweeper, downhill conveyor and bumpers work; crossing the arch says QUALIFIED; results show; round 2 is labelled FINAL; after it you're on the lobby podium with YOU WIN.
- **Done when:** one full solo match runs from lobby back to lobby with no red errors.

#### Step 2.3. When things go wrong in a round
- **Claude Code does:** same switches as 2.2.
- **Steven checks:** falling in the green slime puts you on the last checkpoint (start, top of ramp, bumper garden); Esc > Reset mid-race puts you on your checkpoint; Reset during the countdown keeps you frozen; waiting out the 2:00 timer without finishing says ELIMINATED and sends you to the lobby with "You're out this time".
- **Done when:** all pass.

#### Step 2.4. Two and four players
- **Claude Code does:** same switches as 2.2, plus `SkipReady = true` (so the extra test windows don't need to press PLAY).
- **Steven does:** Test tab > Clients and Servers > 2 players > Start. Then again with 4 players.
- **Steven checks:** with 2: a single final, first to finish wins, the other is eliminated. With 4: round 1 qualifies 3, then a final with 3. The feed (top right) shows who qualified and who was eliminated on every screen. Closing one player window mid-race doesn't stall the round.
- **Done when:** both pass.

#### Step 2.5. Late joiners and phone layout
- **Steven checks:** start a 2-player test. Once the match starts, add a player if Studio lets you add one while the test runs: the new player waits in the lobby with "A match is in progress..." and plays the next match. If Studio can't add a player mid-test, write "not tested" for this line; it gets checked in the soft launch (Step 14.4). Then Play in the phone emulator: banner, counter and big text fit and don't cover DIVE.
- **Done when:** both pass (or the late join is logged as not tested). Stage 2 complete means the core loop works.

---

### Stage 3. Spin City (Phase 3)

#### Step 3.1. Spin City
- **Read first:** `Maps/SpinCity.luau`, `Util/Obstacles.luau`, "Phase 3 checklist" in `docs/06-testing.md`, Phase 3 in `docs/05-known-issues.md`.
- **Claude Code does:** `OnlyMap = "SpinCity"`, `Bots = false`, `IntermissionTime = 5`.
- **Steven checks:** every line of the Phase 3 checklist (Turnstile Alley, the three lanes, three checkpoints, Hammer Row, Tightrope, Turntable, finish). Say which jumps feel too hard or too easy.
- **Done when:** you can finish Spin City by all three lanes and no obstacle jams or jitters.

---

### Stage 4. The first four maps and rotation (Phase 4)

One map per step. Claude Code sets `OnlyMap` to the map, `Bots = false`, `IntermissionTime = 5`. Read the map file, the mode file and the map's section in "Phase 4 checklist" and in `docs/05-known-issues.md` first.

| Step | Map (`OnlyMap`) | Mode | What matters most |
|------|-----------------|------|-------------------|
| 4.1 | Last Tile (`LastTile`) | Survival | Tiles don't drop before GO; after GO they blink and drop; top floor falls to bottom floor; bottom floor falls = out; counter says ALIVE |
| 4.2 | Slime Escape (`SlimeEscape`) | Race, falls knock you out | Slime starts about 10 s after GO, keeps rising, stops below the summit |
| 4.3 | Door Disaster (`DoorDisaster`) | Race | Real doors burst, fake doors are solid, different doors each load, nothing bursts before GO |
| 4.4 | Jump Frenzy (`JumpFrenzy`) | Survival | Jump one beam, dive under the other, both speed up |

#### Step 4.5. Rotation
- **Claude Code does:** all switches back to normal except `Bots = false`, `IntermissionTime = 5`.
- **Steven does:** play three solo matches in a row (6 rounds).
- **Steven checks:** maps change between rounds; the same map doesn't come back straight away; survival and race take turns when they can. Write down which maps came up.
- **Done when:** rotation looks varied. (With 60+ maps, many will be untested ones: if one breaks, note it for Stage 12 and keep going.)

---

### Stage 5. Spectating and the champion (Phase 5)

Checklist: "Phase 5 checklist".

#### Step 5.1. Spectating and placement
- **Read first:** `Controllers/SpectateController.luau`, `Services/SpectateService.luau`, placement in `MatchService.luau`.
- **Claude Code does:** `OnlyMap = "LastTile"`, `Bots = false`, `SkipReady = true`, `IntermissionTime = 5`.
- **Steven does:** Clients and Servers with 3 players. Let one player fall early.
- **Steven checks:** after 3 s the fallen player watches someone still in; arrows / Q / E switch; STOP returns; a lobby player can press WATCH MATCH; ELIMINATED says "You placed 3rd of 3"; a poof shows when someone is knocked out.
- **Done when:** all pass.

#### Step 5.2. The champion moment
- **Read first:** `Services/CelebrationService.luau`.
- **Steven checks:** the winner gets a gold crown that stays through respawns until the next match; confetti over the podium; every camera turns to the champion; the crown count goes up.
- **Done when:** all pass.

---

### Stage 6. Menus and UI (Phase 6)

Checklist: "Phase 6 checklist". Claude Code sets `Bots = false`, `IntermissionTime = 5` unless a step says otherwise.

#### Step 6.1. Loading screen and main menu
- **Read first:** `src/first/LoadingScreen.client.luau`, `Controllers/MenuController.luau`, `Ui/Theme.luau`.
- **Steven checks:** loading screen fades out cleanly; every menu button opens its panel; gamepad B goes back; the version number shows; nothing looks like a generic Roblox button.
- **Done when:** all pass. Write down anything that looks cheap; fixing looks is Stage 15, not now.

#### Step 6.2. Settings, How to Play and the results card
- **Read first:** `src/client/Settings.luau`, `Controllers/ResultsController.luau`.
- **Steven checks:** turning camera shake and speed zoom off works at once; text size Small / Normal / Large changes the HUD; How to Play has four pages; after a match the results card shows your place, rounds survived, KEEP PLAYING / TAKE A BREAK.
- **Done when:** all pass.

#### Step 6.3. Phone and big-screen scaling
- **Steven checks:** in the device emulator, a small phone, a tablet and a 1080p screen: menus and HUD fit, text is readable, DIVE is reachable.
- **Done when:** all pass.

---

### Stage 7. Saved progress, shop, challenges (Phase 7)

Checklist: "Phase 7 checklist".

#### Step 7.1. Turn on saving in Studio (Steven only)
- **Goal:** Studio can save data, so saving can be tested.
- **Claude Code does:** nothing but explain the steps and wait.
- **Steven does:** saving only works in a place that is saved to Roblox. File > Publish to Roblox as a new, **private** experience (or open the one already published). Then Home > Game Settings > Security > turn on "Enable Studio Access to API Services" > Save. Publishing and settings are yours to do; Claude Code can't.
- **Done when:** Steven says it's on. (If he'd rather not publish yet, skip saving: steps 7.2 to 7.5 still work, with "Progress not saved this session".)

#### Step 7.2. XP, coins and levels
- **Read first:** `Services/DataService.luau`, `Services/ProgressionService.luau`, `Shared/Progression.luau`, `Shared/PlayerData.luau`.
- **Claude Code does:** `Bots = false`, `IntermissionTime = 5`.
- **Steven checks:** after a solo match the results card shows +XP and +coins that match the reward table in Part B10; the profile badge updates; leaderstats show Crowns and Level. Stop, Play again: coins, XP and crowns are still there.
- **Done when:** progress saves across sessions (or, without API access, the HUD clearly says it isn't saved).

#### Step 7.3. Shop and Customize
- **Read first:** `Services/InventoryService.luau`, `Services/AppearanceService.luau`, `Shared/Cosmetics.luau`, `Ui/Panels/Shop.luau`, `Ui/Panels/Customize.luau`.
- **Steven checks:** buy something cheap (coins go down), equip it, your look changes at once and after a respawn; you can't buy without enough coins or below the item's level; hats sit right on the head.
- **Done when:** all pass.

#### Step 7.4. Challenges and leaderboards
- **Read first:** `Shared/Challenges.luau`, `Ui/Panels/Challenges.luau`, `Services/LeaderboardService.luau`.
- **Steven checks:** 3 daily and 2 weekly challenges show; progress goes up after a match; CLAIM pays; leaderboards show this server and all-time crowns.
- **Done when:** all pass.

#### Step 7.5. Saving when a player leaves
- **Steven checks:** with saving on, start Clients and Servers with 2 players, play a match, close the window of one player and check Output for save messages with no errors.
- **Done when:** no save errors.

---

### Stage 8. Bots and matchmaking (Phase 8)

Checklist: "Phase 8 checklist". From here on, bots are on unless a step says `Bots = false`.

#### Step 8.1. Bots on the simplest map
- **Read first:** `Services/BotService.luau`, `Bots/Bot.luau`, `Bots/BotBrain.luau`, `Bots/BotBody.luau`, `Shared/BotLogic.luau`, `Maps/WarmUpDash.luau` (`botRoute`).
- **Claude Code does:** `OnlyMap = "WarmUpDash"`, `Bots = true`, `BotFillTo = 8`, `IntermissionTime = 5`.
- **Steven checks:** 7 bots join with original names and their own colours and hats; they run the course, jump, get knocked over, use checkpoints, finish; they show in the feed; you can spectate a bot; the plan is 8 > 5 > 3 > final.
- **Done when:** most bots finish most rounds, and none stands still for more than a few seconds.

#### Step 8.2. Bots on a busy race and a survival map
- **Claude Code does:** `OnlyMap = "SpinCity"`, `BotFillTo = 12`. After that test, `OnlyMap = "LastTile"`.
- **Steven checks:** bots take all three Spin City lanes, get hit by hammers and recover; on Last Tile they keep moving and fall at different times.
- **Done when:** bots look like players, not robots stuck on walls.

#### Step 8.3. A full 16-contestant match
- **Claude Code does:** clear `OnlyMap`; `BotFillTo = nil` (normal 16).
- **Steven checks:** a whole match with 15 bots: plan 16 > 11 > 7 > 4 > final; a bot can win the crown; bots are gone after the match; server FPS on the F3 overlay stays above 45.
- **Done when:** a full match runs with no red errors.

#### Step 8.4. The FRIENDS panel (private server settings)
- **Read first:** `Services/MatchmakingService.luau`, `Ui/Panels/Friends.luau`.
- **Steven checks:** FRIENDS shows OFF / 8 / 12 / 16 / 24; picking one changes how many contestants the next match has; INVITE FRIENDS opens Roblox's invite prompt.
- **Done when:** all pass.

---

### Stage 9. Team mode and the Phase 9 maps

Checklist: "Phase 9 checklist". Claude Code sets `OnlyMap` to the map, `Bots = true`, `BotFillTo = 8`, `IntermissionTime = 5`.

| Step | Map (`OnlyMap`) | Mode | What matters most |
|------|-----------------|------|-------------------|
| 9.1 | Color Clash (`ColorClash`) | Team | Teams split fairly, tiles repaint and can be stolen, team glow and "You're on team SKY!", the counter shows scores, the last team is out |
| 9.2 | Food Avalanche (`FoodAvalanche`) | Race | Food rolls down faster over time, crates give shelter, pieces are cleaned up |
| 9.3 | Tilt Trouble (`TiltTrouble`) | Race | Every platform rocks smoothly, the 3 x 3 grid is crossable |

#### Step 9.4. Cosmetic collections
- **Steven checks:** Shop and Customize show the Snack Pack and Team Spirit set names on their items; buying and equipping one works.
- **Done when:** all pass.

---

### Stage 10. Cheat checks and performance (Phase 10)

Checklist: "Phase 10 checklist".

#### Step 10.1. No false cheat flags
- **Read first:** `Services/MovementValidator.luau`, `Shared/MovementCheck.luau`, `Config.Validation`.
- **Claude Code does:** set `Config.Validation.Enforce = false` for this step only (logging, not pulling back), `OnlyMap = "SpinCity"`.
- **Steven checks:** play normally, including bounce pads, conveyors, wind and dives. Copy every `[MovementValidator]` line from Output.
- **Claude Code then:** tunes `Config.Validation` so normal play gives no strikes, puts `Enforce = true` back.
- **Done when:** a full Spin City run and a test-arena run give no strikes with `Enforce = true`.

#### Step 10.2. Performance on the heaviest maps
- **Read first:** `Services/PerfService.luau`, `Config.Performance`.
- **Claude Code does:** `BotFillTo = 24`, then `OnlyMap` in turn to `WallPanic`, `FoodAvalanche`, `WindTunnel` (three runs).
- **Steven checks:** F3 overlay: server FPS and awake parts; any `[PerfService]` warnings in Output.
- **Done when:** server FPS stays above 45 on all three, or the slow map is listed in `docs/05-known-issues.md` with what's moving too much.

---

### Stage 11. The five newer modes

One step per mode, on the map that introduced it. Claude Code sets `OnlyMap`, `Bots = true`, `BotFillTo = 8`, `IntermissionTime = 5`. Read first: the mode file in `GameModes/`, its logic module in `Shared/`, the map file, the map's checklist section in `docs/06-testing.md` and its entry in `docs/05-known-issues.md`.

| Step | Mode | Map (`OnlyMap`) | Checklist heading in 06-testing.md | What matters most |
|------|------|-----------------|------------------------------------|-------------------|
| 11.1 | Crown | `CrownRush` | Extra mode: Crown Rush (Crown mode) | Circle flashes 3 s then hops; crown time fills only inside; slower when crowded; reaching the goal qualifies |
| 11.2 | Hot Bomb | `BombBowl` | New mode: Hot Bomb on Bomb Bowl | Right number of bombs; touching passes it; no instant pass-back; holders out at time up |
| 11.3 | Collection | `StarCatcher` | New mode: Collection on Star Catcher | Stars pop up and come back; goal qualifies; you keep stars after a fall |
| 11.4 | Pad Grab | `PartyPlaza` | New mode: Pad Grab, on Party Plaza | Roam, then fewer pads light up; claimed pad turns gold; step off and you lose it; repeats until target |
| 11.5 | Freeze Tag | `SnowdriftYard` | New mode: Freeze Tag (Snowdrift Yard) | Frosters glow blue; touch freezes in ice; a Runner nearby thaws in 2 s; right side wins |

For each, Steven also plays one round as each role where there are roles (bomb holder and not; Froster and Runner). If the mode needs a role he didn't get, play again.

**Done when:** each mode's checklist passes. A mode must pass before Stage 12 tests its other maps.

---

### Stage 12. Every remaining map

One map per step, in this order. For every row: Claude Code sets `OnlyMap` to the id, `Bots = true`, `BotFillTo = 8` (4+ for Team and Hot Bomb, 3+ for Freeze Tag), `IntermissionTime = 5`; reads the map file and its checklist section and known-issues entry; Steven runs the checklist section named in the table; Claude Code fixes and tunes only that map.

Finals-only map: Championship Mountain can only be the final. For it, use `Bots = false` (a solo match is 2 rounds, the second is the final), so `OnlyMap` applies to round 2.

| Step | Map | `OnlyMap` | Mode | Checklist heading in 06-testing.md |
|------|-----|-----------|------|------------------------------------|
| 12.1 | Crown Carousel | `CrownCarousel` | Crown | New map: Crown Carousel |
| 12.2 | Clockwork Crown | `ClockworkCrown` | Crown | New map: Clockwork Crown |
| 12.3 | Lighthouse Isle | `LighthouseIsle` | Crown | New map: Lighthouse Isle |
| 12.4 | Pillow Fort | `PillowFort` | Crown | New map: Pillow Fort |
| 12.5 | Sandcastle Siege | `SandcastleSiege` | Crown | New map: Sandcastle Siege |
| 12.6 | Frosty Fuse | `FrostyFuse` | Hot Bomb | New map: Frosty Fuse |
| 12.7 | Seesaw Showdown | `SeesawShowdown` | Hot Bomb | New map: Seesaw Showdown |
| 12.8 | Boombox Ballroom | `BoomboxBallroom` | Hot Bomb | New map: Boombox Ballroom |
| 12.9 | Sky Garden | `SkyGarden` | Hot Bomb | New map: Sky Garden |
| 12.10 | Comet Hill | `CometHill` | Collection | New map: Comet Hill |
| 12.11 | Pearl Reef | `PearlReef` | Collection | New map: Pearl Reef |
| 12.12 | Honey Hive | `HoneyHive` | Collection | New map: Honey Hive |
| 12.13 | Orchard Rush | `OrchardRush` | Collection | New map: Orchard Rush |
| 12.14 | Sushi Spin | `SushiSpin` | Collection | New map: Sushi Spin |
| 12.15 | Pinball Palace | `PinballPalace` | Pad Grab | New map: Pinball Palace |
| 12.16 | Lily Lagoon | `LilyLagoon` | Pad Grab | New map: Lily Lagoon |
| 12.17 | Dodgem Derby | `DodgemDerby` | Pad Grab | New map: Dodgem Derby |
| 12.18 | Grand Clock | `GrandClock` | Pad Grab | New map: Grand Clock |
| 12.19 | Hedge Hollow | `HedgeHollow` | Freeze Tag | New map: Hedge Hollow |
| 12.20 | Mushroom Grove | `MushroomGrove` | Freeze Tag | New map: Mushroom Grove |
| 12.21 | Bouncy Castle | `BouncyCastle` | Freeze Tag | New map: Bouncy Castle |
| 12.22 | Splash Square | `SplashSquare` | Team | New map: Splash Square |
| 12.23 | Firefly Field | `FireflyField` | Team (collect) | New: Team collect objective on Firefly Field |
| 12.24 | Temple Tiles | `TempleTiles` | Team | New map: Temple Tiles |
| 12.25 | Skate Splat | `SkateSplat` | Team | New map: Skate Splat |
| 12.26 | Crystal Quarry | `CrystalQuarry` | Team (collect) | New map: Crystal Quarry |
| 12.27 | Ice Breaker | `IceBreaker` | Survival | Extra map: Ice Breaker |
| 12.28 | Spotlight Stage | `SpotlightStage` | Survival | New map: Spotlight Stage |
| 12.29 | Raft Riot | `RaftRiot` | Survival | New map: Raft Riot |
| 12.30 | Shade Shift | `ShadeShift` | Survival | New map: Shade Shift |
| 12.31 | Treadmill Tumble | `TreadmillTumble` | Survival | New map: Treadmill Tumble |
| 12.32 | Meteor Meadow | `MeteorMeadow` | Survival | New map: Meteor Meadow |
| 12.33 | Pendulum Pier | `PendulumPier` | Survival | New map: Pendulum Pier |
| 12.34 | Weathervane Hill | `WeathervaneHill` | Survival | New map: Weathervane Hill |
| 12.35 | False Footing | `FalseFooting` | Race | Extra map: False Footing |
| 12.36 | Wall Panic | `WallPanic` | Race | Extra map: Wall Panic |
| 12.37 | Factory Frenzy | `FactoryFrenzy` | Race | Extra map: Factory Frenzy |
| 12.38 | Wind Tunnel | `WindTunnel` | Race | Extra map: Wind Tunnel |
| 12.39 | Pirate Panic | `PiratePanic` | Race | Extra map: Pirate Panic |
| 12.40 | Space Scramble | `SpaceScramble` | Race | Extra map: Space Scramble |
| 12.41 | Candy Catastrophe, Volcano Run, Jungle Jump, Toybox Trouble | see note | Race | Extra map: (each name) |
| 12.42 | Bubble Bath Bash, Rooftop Rush, Midnight Museum, Bakery Bustle | see note | Race | New map: (each name) |
| 12.43 | Championship Mountain | `ChampionshipMountain` | Race, finals only | Extra map: Championship Mountain |

Note on 12.41 and 12.42: these are four maps each, but **still one map per prompt**. Paste "Do Step 12.41, map Candy Catastrophe", then "Do Step 12.41, map Volcano Run", and so on. Ids: `CandyCatastrophe`, `VolcanoRun`, `JungleJump`, `ToyboxTrouble`, `BubbleBathBash`, `RooftopRush`, `MidnightMuseum`, `BakeryBustle`.

**Done when (each row):** the map's checklist passes with bots, bots don't get stuck, and nothing in Output is red. A map that can't be fixed quickly: set `enabled = false` in its file, list it in `docs/05-known-issues.md`, and move on. Re-run `lune run tools/list-maps` after changing any map.

---

### Stage 13. Full matches

Claude Code clears every test switch except `IntermissionTime = 5`.

#### Step 13.1. 12-contestant matches
- **Claude Code does:** `BotFillTo = 12`.
- **Steven does:** play 3 full matches.
- **Steven checks:** plan 12 > 8 > 5 > 3 > final; each match takes 8 to 12 minutes; finals are maps that make sense as finals; every round ends on its own; you reach the lobby each time with rewards.
- **Done when:** 3 matches in a row with no red errors.

#### Step 13.2. 24-contestant match
- **Claude Code does:** `BotFillTo = 24`.
- **Steven checks:** 24 > 16 > 10 > 5 > final; server FPS above 45; nothing breaks when the arena is crowded.
- **Done when:** a full 24-contestant match runs cleanly.

#### Step 13.3. Real multiplayer
- **Claude Code does:** `BotFillTo = 8`, `SkipReady = false`.
- **Steven does:** Clients and Servers with 3 players, each presses PLAY; one leaves the queue before the countdown ends.
- **Steven checks:** only queued players are picked; the one who left the queue stays in the lobby; each window shows the same rounds and feed.
- **Done when:** all pass.

#### Step 13.4. Finals that need a replay
- **Claude Code does:** `OnlyMap = "IceBreaker"`, `Bots = false`, `SkipReady = true`. Clients and Servers with 2 players (2 players = a single final).
- **Steven checks:** both players stay on the snow island in the middle (it never breaks) and dodge its sweeper until the timer runs out: the final replays with both, up to 2 extra times, and the feed says so; after that one winner is chosen.
- **Done when:** a final always ends with one champion.

---

### Stage 14. Release prep

Follow `docs/09-release-checklist.md`. Steps marked **(Steven)** there are his: publishing, Roblox settings, questionnaires and anything that costs money. Claude Code prepares everything around them and never does them.

#### Step 14.1. Read-through and known issues
- **Claude Code does:** read `docs/05-known-issues.md`; mark each item fixed, still open or blocker; fix blockers one per commit (each its own prompt if it's more than a few lines).
- **Done when:** no blockers left.

#### Step 14.2. Live config
- **Claude Code does:** section 2 of `docs/09-release-checklist.md` (version `1.0.0`, `DebugHudInLive = false`, `RequireReady = true`, `Enforce = true`); confirm `Config.Testing` is all defaults.
- **Done when:** checks pass.

#### Step 14.3. Store page images
- **Steven does:** screenshots in Studio of Spin City, Color Clash and a final. Claude Code can help him pick angles and write the short description (section 4), but uploading is his.
- **Done when:** Steven has an icon, 3 thumbnails and a description ready.

#### Step 14.4. Publish privately and soft launch (Steven)
- **Steven does:** sections 3 and 6 of the release checklist.
- **Claude Code does:** after Steven's first sessions, read the errors he pastes from the Creator Hub and fix them one per prompt.

---

### Stage 15. After release (bigger work)

These are bigger than one prompt each. Before starting one, ask Claude Code to **write a mini-plan first** (a new doc in `docs/` with its own numbered small steps in the same style as this guide), then do those steps one at a time.

- **15.1 Sounds.** The game has no sounds yet. Plan: a `SoundService`-style module with one table of sound ids, then jump, dive, land, bump, bounce, countdown, qualify, eliminate, win, menu clicks, music. Steven makes or licenses the sounds and uploads them (his account); Claude Code wires the ids in.
- **15.2 Custom characters.** The brief wants original rounded characters made in Blender, with dive, stumble and celebration animations. Today everyone is a plain-coloured default avatar (`Config.Appearance.UniformLook`). Plan the model, rig and animation import before any code.
- **15.3 More cosmetics and costume sets** from the brief (faces, costumes, shoes, gloves, emotes, footstep and elimination effects).
- **15.4 Visual polish** of menus and maps from Steven's notes in Stages 6 and 12.
