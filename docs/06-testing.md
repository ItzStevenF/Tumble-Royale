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

Start (since Phase 2): you spawn in the lobby. Step on the green PRACTICE COURSE pad to reach the test arena; the green pad at its finish brings you back. (In Studio, a match also starts after 20 s; turn that off for long movement sessions by setting `Config.Match.StudioMinPlayers = 99`.) Output window shows `[TumbleRoyale] Server started` and `[TumbleRoyale] Client started` with no red errors.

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

---

## Phase 2 checklist (lobby, rounds, qualification)
Status: **written and build-checked, NOT yet tested in Studio.**

Solo (Play button)
- [ ] You spawn in the lobby (round purple floor, TUMBLE ROYALE sign, podium, pink bounce pads). Top banner reads "Match starting" with a 20 s countdown (one player is enough in Studio).
- [ ] Practice pad sends you to the test arena; falling there puts you back on the last checkpoint instead of killing you; the green pad at the end returns you to the lobby.
- [ ] At 0 you are moved to Warm-Up Dash (far from the lobby), frozen: you can't run, jump or dive. Big text shows WARM-UP DASH and the objective.
- [ ] 3, 2, 1 then GO!; you can move. Timer counts down from 2:00; the chip shows QUALIFIED 0 / 1.
- [ ] Hurdles, ramp, sweeper (knocks you over), downhill conveyor (pushes you downhill, faster), bumpers all behave.
- [ ] Falling into the green slime returns you to the last checkpoint (start, top of ramp, or start of bumper garden). No death screen.
- [ ] Reaching the arch: QUALIFIED! 1st place; round ends; results show; next round (or final) loads. Solo plays 2 rounds, the second is labelled FINAL.
- [ ] After the final: you are put on the lobby podium, "YOU WIN!" shows, then the lobby countdown starts again.
- [ ] Resetting your character (Esc > Reset) mid-race puts you back on your checkpoint. Resetting during the countdown keeps you frozen.
- [ ] Waiting out the 2:00 timer without finishing: ELIMINATED, back to the lobby after the results.

Two or more players (Test > Clients and Servers)
- [ ] With 2 players: the plan is a single final (2 > 1). The first to finish wins; the other is eliminated.
- [ ] With 4 players: round 1 qualifies 3, then a final with 3.
- [ ] The feed (top right) shows "X qualified (1st)" and "Y was eliminated" for everyone.
- [ ] A player who leaves mid-race doesn't stall the round.
- [ ] A player who joins mid-match waits in the lobby with the hint "A match is in progress..." and plays the next match.
- [ ] Eliminated players see "You're out this time" in the lobby.
- [ ] Output shows no errors from MatchService, MapLoader, RespawnService or MatchHud.

Phones / gamepad
- [ ] The banner, counter and big text fit on a phone screen in the device emulator and don't cover the DIVE button.

## Phase 3 checklist (Spin City)
Status: **written and build-checked, NOT yet tested in Studio.**

Tip: to force Spin City, set `enabled = false` in `Maps/WarmUpDash.luau` (or give Spin City a high `weight`) while testing, and change it back afterwards.

- [ ] The round loads Spin City: big SPIN CITY sign behind the start, 24 spawn spots, intro text "Jump the turnstiles, pick a lane...", timer 3:00.
- [ ] Turnstile Alley: the two long yellow bars and two short green ones spin at floor level; jumping clears them; getting hit knocks you over. The bars never touch each other or the side rails.
- [ ] Checkpoint 1 at the PICK A LANE sign: fall after it and you come back there.
- [ ] Belt Lane (left, dark belt): pushes you forward faster than walking; the peach walls slide side to side and can shove you off into the slime.
- [ ] Saucer Hop (centre): three purple discs spin (middle one the other way), carry you round, and a running jump clears each gap.
- [ ] Sky Bridge (right): the pink pad throws you up onto the light-blue bridge. One orange hammer swings across it. At the end you drop onto the next plaza. Note if the jump onto the bridge is too hard or too easy.
- [ ] Checkpoint 2 at the second plaza.
- [ ] Hammer Row: three hammers swing left-right across the bridge, out of step with each other, and knock you away on contact. They never hit the gantry posts and keep swinging after hitting a player.
- [ ] Tightrope (thin purple beam on the left of Hammer Row): hammers never reach it; it is easy to fall off.
- [ ] Checkpoint 3 at the third plaza.
- [ ] Turntable: the big green disc turns slowly, the six pink posts ride round with it and knock you; you can cross it to the far side.
- [ ] Final belt pushes you forward; the small pink bumpers knock you; the ramp leads up to the gold finish plaza.
- [ ] Crossing the FINISH arch qualifies you. Falling anywhere puts you on the last checkpoint.
- [ ] Output shows no warnings from SurfaceService ("must be unanchored", "needs a BasePart...").
- [ ] With 4+ players (Clients and Servers), hammers, discs and the Turntable move the same for everyone.

## Phase 4 checklist (four new maps, Survival mode, rotation)
Status: **written and build-checked, NOT yet tested in Studio.**

Tip: to force one map, set `enabled = false` on the others in `src/server/Maps/` while testing (put them back afterwards). Solo survival rounds run until you fall or the timer ends.

Last Tile (Survival)
- [ ] Two floors of checkered tiles; the HUD counter shows ALIVE n / target instead of QUALIFIED.
- [ ] Tiles do NOT drop during the intro or the 3-2-1, even though you are standing on them.
- [ ] After GO, a tile you stand on blinks red and drops after about half a second. Standing still always drops it.
- [ ] Falling through the top floor lands you on the bottom floor (you're still in). Falling through the bottom floor into the slime: ELIMINATED, sent to the lobby.

Slime Escape (Race, falls knock you out)
- [ ] Slime starts rising about 10 s after GO and keeps climbing. Getting caught or falling in: ELIMINATED.
- [ ] Sweeper, stepping pads, the dark Backslide belt (pushes you back down), the side hop blocks, the two sliding platforms, and the summit ramp all work.
- [ ] The finish arch on the summit qualifies you; the slime stops below the summit.

Door Disaster (Race)
- [ ] Five walls of six doors. Running into a real door bursts it open (flies away, fades). Fake doors are solid.
- [ ] Different doors are real each time the map loads. Burst doors stay open for players behind you.
- [ ] Doors don't burst during the intro/countdown. Checkpoints after walls 2 and 4; bumpers and a sweeper between the last walls.

Jump Frenzy (Survival)
- [ ] Beams are still until GO, then the yellow low beam and the red high beam turn in opposite directions.
- [ ] Jumping clears the yellow beam; diving gets you under the red one. Getting hit knocks you; off the edge = ELIMINATED.
- [ ] Every 8 s both beams get faster.

Mode, rotation and finals
- [ ] With 3+ players in a survival round, the round ends as soon as only the target number are left.
- [ ] A survival final that times out with 2+ players left: the feed says they play it again, and the final replays (at most twice more).
- [ ] Consecutive rounds tend to switch between Race and Survival maps.
- [ ] No errors in Output from BreakablesService, MatchService ("map start failed" / "map update failed"), Survival or the maps.

## Phase 5 checklist (spectating, placement, championship)
Status: **written and build-checked, NOT yet tested in Studio.**

Tip: use Test > Clients and Servers with 3 players so one can get knocked out while others play.

Spectating
- [ ] Get knocked out (fall off a survival map). About 3 s later your camera follows a player still in the round; the bottom panel says SPECTATING and their name.
- [ ] The arrow buttons, Q / E and L1 / R1 switch between players still in the round. You can still orbit and zoom.
- [ ] STOP (or B on a gamepad) puts the camera back on your own character.
- [ ] If the player you watch qualifies or is knocked out, the camera moves to someone else after a moment; if nobody is left, it returns to you.
- [ ] A player waiting in the lobby during a match sees a WATCH MATCH button; it starts spectating. The button is gone between matches.
- [ ] When the next round starts and you're in it, spectating stops by itself.

Placement and knockouts
- [ ] Knocked out mid-round: a coloured burst where you were, then "ELIMINATED / You placed Nth of M" (N counts down as players drop).
- [ ] Knocked out at the end of a round (didn't qualify): everyone in that group shows the same place.
- [ ] The feed reads "Name was eliminated (9th)".

Championship
- [ ] The winner gets a gold crown on their head, which stays through a respawn and is removed when the next match starts.
- [ ] Confetti pours over the podium for several seconds.
- [ ] Everyone else's camera looks at the champion during the celebration, then returns to their own character. Their banner says who won and their own place.
- [ ] The winner's `Crowns` attribute goes up by 1 (check in the Properties window under the Player).
- [ ] No errors in Output from CelebrationService, SpectateService or SpectateController.

## Phase 6 checklist (menus and UI)
Status: **written and build-checked, NOT yet tested in Studio.**

Loading and menu
- [ ] On Play, the purple TUMBLE ROYALE loading screen shows with hopping blobs and a tip, then fades out. No default Roblox loading screen.
- [ ] The main menu opens after it: PLAY plus six buttons, dimmed background. X, M, or B (gamepad) closes it.
- [ ] MENU button (top left) and the queue pill ("NOT IN QUEUE") show in the lobby and hide while you're in a round.
- [ ] Each panel opens and BACK returns to the main menu. Customize, Shop, Challenges and Leaderboards say "coming soon".
- [ ] How to Play: arrows flip through 4 pages.

Queue
- [ ] Before pressing PLAY, the banner says "Press PLAY to join! (0/1 ready)" and no match starts.
- [ ] PLAY closes the menu, the pill turns green "IN THE QUEUE", and the countdown starts. Reopening the menu shows LEAVE QUEUE; pressing it stops the countdown.
- [ ] With 2 test clients, only the one who pressed PLAY is put in the match (needs `MinPlayers` lowered to 1 for this test, or both ready).

Settings
- [ ] Camera shake OFF: no shake when a hammer hits you. Speed zoom OFF: field of view stays still while running and diving.
- [ ] Screen text size: Small / Normal / Large visibly resizes the menu and HUD panels.
- [ ] Control hints OFF hides the lobby hint line and the spectate key hint.

Results and scaling
- [ ] After a match, back in the lobby, a MATCH RESULTS card shows your place (or CHAMPION!), rounds survived and crowns. KEEP PLAYING keeps you queued; TAKE A BREAK takes you out.
- [ ] Phone emulator: menu and HUD are smaller but readable, nothing runs off screen. Big monitor: a little larger.
- [ ] No errors in Output from MenuController, ResultsController, ReadyService, Theme or LoadingScreen.

## Phase 7 checklist (customization and saved progression)
Status: **written and build-checked, NOT yet tested in Studio.**

Setup: Game Settings > Security > **Enable Studio Access to API Services** must be ON, and the place must be published, or nothing saves (the badge then says "Progress not saved this session").

Saving
- [ ] First join: badge top right shows LV 1, 0 coins, 0 crowns. Output has no DataService errors.
- [ ] Play a match, stop, play again: level, XP, coins, crowns, owned items, equipped items and settings come back.
- [ ] With API access OFF: game still works, badge says "Progress not saved this session".

Rewards and level
- [ ] After a match the results card shows "+N XP +N coins"; the badge XP bar fills; on a level-up the card says LEVEL UP.
- [ ] Leaderboard (Tab list) shows Crowns and Level columns.

Shop and Customize
- [ ] Shop: tabs for Colour, Accent, Hat, Trail, Victory; tiles show price (gold if you can afford it) or "Level N" in red when locked. Buying with too few coins shows "Not enough coins." (To test buying, win a few matches or raise `Progression.Rewards` amounts temporarily.)
- [ ] Buying moves the item to Customize; tapping it there says WEARING and your character changes straight away.
- [ ] Each hat sits on the head the right way up and doesn't block movement; hats hide while you wear the champion crown.
- [ ] Trails show behind you when running. Victory burst colours play when you qualify a round.
- [ ] Avatar clothes and accessories are removed (UniformLook). Body is your chosen colour, hands/feet the accent colour.

Challenges and leaderboards
- [ ] Challenges panel shows 3 DAILY and 2 WEEKLY rows with progress bars. Playing raises progress; a finished one shows CLAIM, which pays coins and changes to CLAIMED.
- [ ] Leaderboards panel shows ALL TIME (may be empty in Studio) and THIS SERVER.
- [ ] No errors in Output from DataService, ProgressionService, InventoryService, AppearanceService, LeaderboardService, ProfileController or the panels.

## Phase 8 checklist (AI contestants and matchmaking)
Status: **written and build-checked, NOT yet tested in Studio.**

Bots join
- [ ] Press PLAY alone. After the countdown the message says "Adding AI contestants..." and about 15 bots appear in the lobby, then everyone goes to the first map. No errors in Output.
- [ ] Bots have different body colours, many wear hats or trails, and have original names over their heads.
- [ ] Bots stand still during the intro and countdown, then run at GO.

Bots race
- [ ] Warm-Up Dash: most bots reach the finish; some jump the hurdles, others go through the gaps; the sweeper knocks some over.
- [ ] Spin City: bots split between the belt lane and the disc lane, and between the hammer bridge and the tightrope; none try the bounce pad.
- [ ] Door Disaster: bots run at doors, back off from solid ones and try another; doors a bot bursts stay open for others.
- [ ] Slime Escape: bots zig-zag the pads; some fall into the slime and are knocked out.
- [ ] A bot that falls in a checkpoint map respawns at its checkpoint and carries on from there.
- [ ] Bots qualify and get eliminated in the feed like players; some are slow, some fast, a few make silly mistakes.

Bots survive
- [ ] Last Tile: bots keep moving and avoid holes; they fall through over time.
- [ ] Jump Frenzy: bots hop the beams (not always) and get knocked off.

Match
- [ ] A bot can win the final: it gets the crown on the podium and the camera turns to it.
- [ ] After the match all bots disappear and the lobby is back to real players only.
- [ ] Eliminated: WATCH MATCH lets you spectate bots too (their names show).
- [ ] Your rewards still arrive; bots never show up on leaderboards.

Matchmaking
- [ ] MENU > FRIENDS shows PUBLIC SERVER and "AI contestants fill matches to 16".
- [ ] In Studio (counts as owner) the OFF / 8 / 12 / 16 / 24 buttons show; picking 8 makes the next match 8 contestants; OFF means no bots (then 1 player still starts in Studio).
- [ ] INVITE FRIENDS opens the Roblox invite prompt in a live game.
- [ ] Performance: with 16 bots, Developer Console (F9) > server script time stays low and there's no lag.

## Phase 9 checklist (Team mode, three maps, cosmetic collections)
Status: **written and build-checked, NOT yet tested in Studio.**

Tip: to force a map, temporarily set every other map's `enabled = false` (or raise its `weight` a lot), and put bots on so Color Clash has its 4 contestants.

Color Clash and Team mode
- [ ] With 4+ contestants (bots count), Color Clash comes up as a normal round, never as the final.
- [ ] Intro says "Team" and the objective about painting. Everyone gets a coloured glow; you see the hint "You're on team ...!".
- [ ] Running over tiles paints them your team's colour; running over another team's tile steals it. The counter at the top shows team scores, best first, and updates as you paint.
- [ ] The centre sweeper and bumpers knock you around. Falling off the edge respawns you at your spawn spot and you can keep painting.
- [ ] At time up the lowest team is knocked out together; everyone else qualifies. With 24 contestants in the first round there are 3 teams of 8; smaller rounds get 2 to 4 teams depending on how many the round plan wants through.
- [ ] The glow and the hint are gone after the round. The next round works normally.
- [ ] Bots join teams, wander the floor and paint tiles.

Food Avalanche
- [ ] Food starts dropping at the top about 3 seconds after GO and rolls down the hill toward you.
- [ ] Touching a piece knocks you flying; the crates give shelter. Pieces disappear at the bottom.
- [ ] Food comes more often as the round goes on, but never more than 14 pieces at once.
- [ ] Checkpoint halfway up works; the finish arch at the top qualifies you.
- [ ] Bots climb and sometimes get bowled over.
- [ ] Server performance stays fine with food rolling (F9 > server script time and physics).

Tilt Trouble
- [ ] All platforms rock smoothly at GO and while you stand on them (no jitter, no drifting away).
- [ ] Section 1 planks roll side to side; Section 2 planks dip nose to tail; the grid wobbles both ways.
- [ ] The gaps can be jumped, and it's hard but fair. Both checkpoints and the finish work.
- [ ] Bots cross (choosing the left or right lane of long planks) and some fall.

Cosmetics
- [ ] Shop shows the 12 new items; their tiles have a small SNACK PACK or TEAM SPIRIT label.
- [ ] Buying and equipping each new hat shows it on your head in a sensible place: Cupcake Cap, Snack Stack, Sun Visor, Pennant Cap.
- [ ] Sprinkles and Team Colours trails, and Popcorn Pop and Fireworks bursts, show their colours.
- [ ] Old saves still load (no items lost).

## Phase 10 checklist (movement check, limits, performance, release prep)
Movement check (watch Output for `[MovementValidator]`)
- [ ] Play a whole match normally on every map, including bounce pads, Slime Escape's slope, wind and conveyors, diving and getting knocked by sweepers and food: no `[MovementValidator]` lines and no being pulled back.
- [ ] Respawns after a fall, the start of each round and returning to the lobby never cause a strike.
- [ ] Cheat test (Studio only): in the command bar on the **client** view, move your character 200 studs sideways (`game.Players.LocalPlayer.Character:PivotTo(CFrame.new(200, 20, 0))`). You are put back within a second and Output shows a teleport strike.
- [ ] Teleport to a race finish arch the same way: you are put back and do not qualify.
- [ ] Set `Config.Validation.Enforce = false`: the same test logs a strike but leaves you where you went.
- [ ] Use the Studio network settings (incoming replication lag) to add lag: honest play still isn't pulled back, or only rarely.

Limits
- [ ] Open the Leaderboards panel and switch tabs quickly many times: it keeps showing the lists (never goes blank) and Output shows no errors.

Performance and release
- [ ] Press F3 in Studio: the overlay shows Server FPS and awake parts, and they change while Food Avalanche is running.
- [ ] If server FPS drops below 45 for a few samples, Output shows one `[PerfService]` warning naming the map.
- [ ] The main menu shows the version (`v0.10.0`) at the bottom right.
- [ ] In a published test place (not Studio), F3 does nothing.
- [ ] Read `docs/09-release-checklist.md` and decide which steps to do next.

## Extra map: False Footing (race)
- [ ] The map loads with two fields of round pads; all pads look the same before anyone touches them.
- [ ] Landing on a pad that holds turns it bright (footprint) for everyone.
- [ ] Landing on one that doesn't: it shakes for a moment, then drops away and you fall into the slime and respawn (at the start, or at Breather Island after the checkpoint). The pad stays gone.
- [ ] There is always a way across: try several rounds (the safe pads change every round).
- [ ] Hops between neighbouring pads, including one column sideways, are possible without diving. If not, note which.
- [ ] The finish line qualifies you.
- [ ] Bots cross: some fall on bad pads, and later bots tend to follow footprints.
- [ ] In the Explorer on the client (Play, then the Client view), nothing on a pad shows whether it will hold.

## Extra map: Wall Panic (race)
- [ ] The 8 rows of wall blocks move smoothly up and down at GO, in a wave so there's usually a gap somewhere in each row.
- [ ] A raised wall is too high to jump over; a sunk wall can be run over without tripping.
- [ ] Standing on a block as it rises carries you up and back down without jitter or being flung.
- [ ] Nobody can fall into the slots under the walls.
- [ ] After the checkpoint (z 92) the walls move faster. The checkpoint and finish work.
- [ ] Bots get through (slowly is fine) and don't stay stuck behind one wall for the whole round.
- [ ] F3: server FPS stays reasonable with all the walls moving.

## Extra mode: Crown Rush (Crown mode)
- [ ] The intro shows the Crown objective; the HUD counter reads "CROWNED 0 / n".
- [ ] A gold circle with a light column and a floating crown appears at GO. Standing in it raises "Your crown time" in the hint.
- [ ] With more than 4 people in it, time rises at half speed.
- [ ] The circle flashes for about 3 seconds, then hops to another spot (never the same one). Terrace spots can be reached by jumping up.
- [ ] Reaching 15 s qualifies you (place shown, counter goes up). The round ends when enough have qualified.
- [ ] If time runs out, the people with the most crown time take the remaining places; anyone with 0 is out.
- [ ] Falling off respawns you on the spawn ring and keeps your crown time.
- [ ] The hint and attributes are gone in the next round.
- [ ] Bots wander, then head for the circle a moment after it moves; some get pushed off by the sweeper and bumpers.
- [ ] How to Play (main menu) lists CROWN.

## Extra map: Ice Breaker (survival)
- [ ] The pond is round, slippery ice; the snow island in the middle is not slippery and doesn't flicker where it meets the ice.
- [ ] About 6 s after GO the first crack: a line of slabs turns white and shakes, then sinks. Later cracks come faster.
- [ ] No hole opens without the white warning first. The island never breaks.
- [ ] Falling into the water knocks you out; the last players standing qualify (or win, in a final).
- [ ] The sweeper on the island pushes people off it.
- [ ] Bots slide around, move off white slabs, and some fall in.
- [ ] Last Tile and Jump Frenzy bots still play normally after the bot change.

## Extra map: Factory Frenzy (race)
- [ ] Dock belts carry you back toward the start (middle one fastest); you can still run forward on all three.
- [ ] Crates slide across the belts and knock into you; they don't get dragged or stuck.
- [ ] The press belt pushes you toward the open side; the wall on the other side holds you.
- [ ] Presses slam down and knock you away; they never hit their frames or jam.
- [ ] Robot arms in the Sorting Bay turn in opposite directions and knock people around.
- [ ] Both checkpoints and the finish work; falls return you to the last checkpoint.
- [ ] Bots get through all three sections; some take the wall-side lane past the presses.

## Extra map: Wind Tunnel (race)
- [ ] Breezeway: each crosswind stretch blows one way, rests, then blows the other way; the fan on the blowing side shows blue, amber just before.
- [ ] Standing still in a crosswind slides you sideways; running straight through near the middle usually keeps you on the bridge.
- [ ] Calm pockets (with short rails) have no wind.
- [ ] Headwind Steps: the gust slows you a lot but never stops you; the ceiling fan lights amber about a second before each gust.
- [ ] Jumping a gap during a gust can fall short; jumping in the calm makes it.
- [ ] Turnabout: the wind turns slowly in a full circle and the floating arrow points the same way.
- [ ] Both checkpoints and the finish work; falls return you to the last checkpoint.
- [ ] Bots get pushed by the wind like players (watch one stand in a crosswind), some wait at a step gap during a gust, and most finish.
- [ ] Test arena wind tunnel still pushes both you and bots.

## Extra map: Pirate Panic (race)
- [ ] Ships sail side to side; standing on a deck carries you along without sliding off.
- [ ] You can jump dock to ship, ship to ship and ship to pier when they line up; mistimed jumps land in the sea and send you back.
- [ ] The mast blocks you (run around it); the sail doesn't.
- [ ] The big deck rolls slowly side to side.
- [ ] Each cannon's mouth glows orange just before it fires; cannonballs roll across the deck and knock you back.
- [ ] Cannonballs disappear after leaving the deck (no pile-up).
- [ ] The three planks rock; the anchor swings over the middle one and knocks you off.
- [ ] Both checkpoints and the finish work.
- [ ] Bots wait at the dock edge for a ship (some jump too early and fall), jump cannonballs, and pick different planks.

## Extra map: Space Scramble (race)
- [ ] Past the glowing line, jumps go much higher and farther and you fall slowly; the launch pad behind it feels normal.
- [ ] Every Moon Hops gap can be cleared with a running jump; the middle rock drifts side to side and carries you.
- [ ] Sweepers on the Orbit Deck knock you a long way in low gravity.
- [ ] Star tiles flash and drop a moment after you land, then come back after about 3 s.
- [ ] After leaving the map (finish, elimination or respawn in the lobby) gravity is normal again.
- [ ] Both checkpoints and the finish work.
- [ ] Bots float like players, take both sides on the first and last rock rows, and most reach the finish.

## Extra map: Candy Catastrophe (race)
- [ ] The syrup floor slows you to under half speed; stepping onto the checkpoint platform gives full speed back.
- [ ] Gumdrops bounce you high, and you move at full speed while in the air from one.
- [ ] The two candy-cane sweepers turn without touching each other.
- [ ] The lollipops spin and carry you; the 2-stud gaps can be jumped; the chocolate sends you back to checkpoint 1.
- [ ] Gummy blocks slide across and knock you back; the caramel strip slows you between them.
- [ ] Both checkpoints and the finish work.
- [ ] Bots are slowed in the syrup and caramel too, and most finish.

## Extra map: Volcano Run (race, falls knock you out)
- [ ] The lava flow waits about 12 s after GO, then moves along the course behind you and slowly speeds up.
- [ ] Touching the lava flow, or being behind its front edge, knocks you out; falling into the lava below does too.
- [ ] Vents glow red, then a fire column bursts up and throws you into the air; it sinks away after about a second.
- [ ] Red circles appear on the bridge and a rock lands on each one about 1.4 s later, knocking you away; rocks and circles clear up.
- [ ] Crust tiles shake and drop a moment after you step on them and don't come back.
- [ ] Reaching the finish qualifies you; the lava stops before the finish plaza.
- [ ] Bots run the course; weaker ones get caught by vents, rocks or the lava.

## Extra map: Jungle Jump (race)
- [ ] The six logs over the river roll, each the opposite way to the one before; you can hop log to log, and falling in the river sends you back to the start or your checkpoint.
- [ ] In the Spike Hall, tiles glow orange about a second before their spikes shoot up; tiles take turns in a checkerboard so there is always a safe tile next to you.
- [ ] Standing on a tile while its spikes are up sends you back to checkpoint 1; standing next to it doesn't.
- [ ] The three stone idols swing across the bridge and knock you off if they hit you.
- [ ] Reaching the temple gate finish qualifies you.
- [ ] Bots cross the logs, jump over or wait at glowing tiles, and get past the idols some of the time; weaker ones fail more.
- [ ] Other maps: bots behave as before (the `Danger` check only matters where a floor has that attribute).

## Extra map: Toybox Trouble (race)
- [ ] The giant toy blocks step up and down with small gaps; the two toy-train wagons in the middle row slide side to side together and carry you.
- [ ] Falling to the carpet sends you back to the start or your checkpoint.
- [ ] Toy cars drive back and forth in four lanes at different speeds and knock you away; the spinning-top posts between lanes stay out of the cars' way.
- [ ] The mattress bounces you on every landing; the pillows push you; the mobile's arm sweeps round above the middle of the bed.
- [ ] Reaching the nightstand finish qualifies you.
- [ ] Bots cross the blocks and wagons, get through the cars some of the time and bounce over the bed.

## Extra map: Championship Mountain (race, finals only)
- [ ] It only comes up as the final, never in an earlier round.
- [ ] The icy Glacier Steps are slippery and each is a little higher; you can make every jump.
- [ ] On Gale Ridge each stretch's lamp turns amber, then blue while the wind pushes you sideways; the wind swaps sides and the two stretches are out of step. The two hammers swing across the ridge.
- [ ] The stone pistons bob up and down and you can climb from one to the next.
- [ ] Snow tiles on the cornice drop a moment after you step on them and come back after about 4 s.
- [ ] The summit disc turns and the gold bar above it turns the other way; you can jump it.
- [ ] Falling sends you back to your last checkpoint (three on this course).
- [ ] The first contestant over the summit line wins the show.
- [ ] Bots climb the course; weaker ones get blown off the ridge or knocked by the hammers more often.

## New mode: Hot Bomb on Bomb Bowl (needs 4+ contestants; add bots)
- [ ] At GO some contestants get a dark bomb with a glowing fuse over their head (24 players: 8 bombs; never more than half). The HUD counter shows BOMBS n.
- [ ] Your hint says whether you have a bomb.
- [ ] Touching (getting within about 4 studs of) someone without a bomb passes yours to them; they can't pass it straight back for about 1.5 s.
- [ ] The fuse light blinks faster as the timer runs down.
- [ ] When time runs out, each bomb goes off (harmless bang) and its holder is knocked out; everyone else qualifies.
- [ ] Falling off (e.g. a bounce pad over the wall) respawns you and you keep your bomb.
- [ ] A holder leaving the game passes their bomb to someone else (count stays the same).
- [ ] Bots holding a bomb chase others; bots without one run from nearby holders; weaker bots are slower to react.
- [ ] Hot Bomb never comes up as the final, and not with fewer than 4 contestants.

## New mode: Collection on Star Catcher (2+ contestants; add bots)
- [ ] Ten glowing stars bob around the islands at GO; the HUD hint shows how many you have out of 8.
- [ ] Running into a star takes it (your count goes up) and another appears somewhere else about 2 s later.
- [ ] The bounce pads on the east and west islands launch you onto the high ledges, where stars also appear.
- [ ] Reaching 8 stars qualifies you; the HUD counter shows DONE n / target.
- [ ] When time runs out, the rest of the places go to whoever has the most stars; anyone with none is out.
- [ ] Falling off respawns you on the centre island and you keep your stars.
- [ ] Bots go for stars, cross the bridges rather than walking off the edge, and weaker bots are slower to notice stars.

## New map: Splash Square (Team mode, 4+ contestants; add bots)
- [ ] It comes up as a normal round with 4+ contestants, never as the final.
- [ ] The floor is a round square of stones; running over a stone paints it your team's colour, and the counter updates.
- [ ] The four yellow rollers move back and forth in their lanes and knock you aside without killing you; they never reach the spawn ring.
- [ ] The fountain in the middle bounces you off.
- [ ] Falling off respawns you at your spawn; when time runs out the team with the fewest stones is out.
- [ ] Bots wander, paint and mostly get out of the rollers' way.

## New map: Crown Carousel (Crown mode, 2+ contestants)
- [ ] The gold circle starts on the carousel in the middle and hops between the carousel, the four stands and the four sweeper bars, flashing first.
- [ ] Standing in it fills your crown time (slower when crowded); reaching the goal qualifies you.
- [ ] The four short sweepers knock you over but can be jumped; they never reach the spawn ring.
- [ ] Crown Rush still builds its crown circle as before (it now uses `Util/CrownZone.luau`).
- [ ] Bots follow the circle onto the stands and the carousel.

## New map: Frosty Fuse (Hot Bomb, 4+ contestants; add bots)
- [ ] The rink is slippery; the boards keep you in.
- [ ] The four belts carry you clockwise round the middle (seen from above) and meet at the corners without gaps or overlaps.
- [ ] The snowman and corner bumpers bounce you off.
- [ ] Bombs pass on touch, blink faster near the end, and holders are out when time runs out.
- [ ] Bots chase and flee on the ice and use the belts without getting stuck on the boards.

## New map: Comet Hill (Collection, 2+ contestants)
- [ ] The hill has three steps you can hop up; eight stars glow across all three rings.
- [ ] The three short bars on the middle ring and the long bar on the summit knock you over and can be jumped.
- [ ] Grabbing 7 stars qualifies you; time up ranks the rest by stars.
- [ ] The comet and its tail hang far overhead and never get in the way.
- [ ] Bots climb the steps to reach stars and don't stall at a step edge.

## New map: Spotlight Stage (survival, can be the final)
- [ ] The stage is round: a centre disc with a sweeper, and four rings of wooden tiles that meet without gaps.
- [ ] About 5 s in, a wedge of tiles glows red and wobbles, the nearest lamp goes dark, then those tiles drop. Blackouts come faster over time.
- [ ] At about 40 s and 75 s the outermost ring left glows red and drops (the stage shrinks).
- [ ] The centre disc never drops. Falling into the pit knocks you out.
- [ ] Bots standing on a red tile step off after a moment (slower bots sometimes too late); bots in Ice Breaker still behave.

## New: Team collect objective on Firefly Field (4+ contestants; add bots)
- [ ] Firefly Field comes up as a normal round with 4+ contestants, never as the final.
- [ ] Each player gets a team glow; the hint says to grab the glowing pick-ups for your team.
- [ ] Green fireflies bob over the meadow; catching one adds 1 to your team on the counter, and another appears elsewhere.
- [ ] Windmill sweepers knock you over; haystacks bounce you; falling off respawns you.
- [ ] When time runs out, the team with the fewest fireflies is out.
- [ ] Bots go for fireflies they can see.
- [ ] Star Catcher and Comet Hill still work the same (Collection mode now uses the shared StarField).

## New map: Raft Riot (survival, can be the final)
- [ ] Seven wooden rafts rock on the lake, each in its own rhythm; the gaps between them can be jumped.
- [ ] Everyone starts on the six outer rafts (four each).
- [ ] The wind blows east or west, rests, then north or south, and so on. Before each gust the lantern on the side it comes from glows amber, then blue while it blows.
- [ ] Falling into the lake knocks you out.
- [ ] Bots move between rafts and are pushed by the wind like players.

## New map: Shade Shift (survival, can be the final)
- [ ] The floor starts white; after about 3 s the tiles take colours and the board shows one colour with its name and a countdown.
- [ ] At zero, every tile of another colour turns see-through and drops you; the called colour stays solid.
- [ ] After about 2.5 s the floor comes back white ("GET READY"), then the next call starts.
- [ ] Countdowns get shorter and more colours appear as the round goes on; there is always at least a few tiles of the called colour.
- [ ] Bots move onto the called colour (slower bots sometimes too late).

## New map: Bubble Bath Bash (race)
- [ ] The soap ramp is slippery; the three rubber ducks knock you aside, and the side rails keep most people on.
- [ ] Landing on a sponge bounces you up; you can bounce row to row to the second soap dish (checkpoint 1).
- [ ] Inside the bubble column you fall slowly and jump far; pads 2 and 4 bob up and down.
- [ ] Checkpoint 2 on the faucet ledge works after a fall.
- [ ] The plug turns slowly and the soap bar sweeps the other way; you can cross it to the tub rim and the finish.
- [ ] Falling in the bath water sends you back to your last checkpoint.
- [ ] Bots finish the course at different speeds, sometimes falling off a sponge or a bubble pad.

## New mode: Pad Grab, on Party Plaza
- [ ] At GO the 24 pads drift through soft colours and the hint says to move around.
- [ ] After 5 to 8 s some pads light up bright (counter "PADS n · PLAYERS m", fewer pads than players) and the hint says GRAB A PAD.
- [ ] Standing on a lit pad turns it gold and the hint says you've got one; a second player can't take it while you stay on.
- [ ] Getting knocked off (the sweeping bar or a dive) frees the pad for someone else.
- [ ] When the 5 s grab ends, everyone without a pad is out and sent to the lobby; never below the qualify target.
- [ ] The pads go dark and it repeats until only the target is left; they qualify.
- [ ] Solo test: you get 1 pad each call; miss it and you're out; the timer running out qualifies you.
- [ ] As a final (target 1): the last one holding a pad wins.
- [ ] Falling off the plaza respawns you (you're not out for falling).
- [ ] Bots wander, then run for a free lit pad (slower bots later), switch if someone beats them to it, and stand on it.

## New map: Pinball Palace (Pad Grab)
- [ ] 24 pads in a grid with no pad in the middle (the launcher bumper is there).
- [ ] The walls keep everyone on the table; bumpers bounce you away.
- [ ] The four flipper bars spin (alternate directions); standing on a pad near one means hopping it.
- [ ] Nobody spawns inside a bumper or a wall.
- [ ] Bots reach lit pads round the bumpers and flippers.

## New map: Rooftop Rush (race)
- [ ] The three roof hops can be jumped; roof B is a little higher.
- [ ] Checkpoint 1 at the start of Crane Alley; the three wrecking balls swing across the roof and knock you down or off.
- [ ] The three cradles slide side to side; you can jump from cradle to cradle to the Vent Roof.
- [ ] Checkpoint 2 on the Vent Roof works after a fall.
- [ ] Running over an air vent launches you up onto the High Roof (9 studs up).
- [ ] Glass panels crack and drop about 0.6 s after you step on them and come back after 3 s.
- [ ] The finish on the helipad works; falling into the street sends you back to your checkpoint.
- [ ] Bots make it up the vent and across the glass (some fall).

## New map: Clockwork Crown (crown)
- [ ] At GO the hour hand (low, dark) turns slowly one way and the minute hand (high, red) faster the other way; they cross without touching.
- [ ] You can jump the hour hand and dive under the minute hand; getting hit knocks you back (or off the edge, then you respawn).
- [ ] Nobody spawns inside a hand.
- [ ] The gold circle hops between the rim spots and the inner spots; standing in it fills your crown time.
- [ ] Bots follow the circle and hop or duck the hands.

## New map: Seesaw Showdown (hot bomb)
- [ ] The board rocks smoothly front to back (about 4 studs up and down at the edges), with no jitter or drifting.
- [ ] The rails and barrels move with the board; barrels knock you back.
- [ ] Players and bots ride the board without sliding through it; you can fall through a rail gap and respawn above the board.
- [ ] Nobody spawns inside the board, whatever its tilt.
- [ ] Bombs pass on touch, and bots chase and flee as on the other bomb maps.

## New map: Pearl Reef (collection)
- [ ] Jumps float everywhere on the reef (low gravity), and stop floating if you're knocked out of it.
- [ ] You can hop onto the low shelves, and bounce off a jellyfish to land on its tower.
- [ ] The current pushes you toward +X in the middle strip only.
- [ ] The eel sweeps round the middle without hitting the shelves.
- [ ] Pearls are white, count toward the goal, and come back after you grab them.
- [ ] Bots collect floor and shelf pearls and don't get stuck under the towers.

## New map: Temple Tiles (team)
- [ ] All four tiers have stones edge to edge, with no gaps or holes between tiers.
- [ ] Stones paint in your team's colour and can be stolen; the HUD counts them.
- [ ] The four sleds slide along the bottom ring without touching each other at the corners, and knock you aside.
- [ ] The 2-stud steps are easy to hop, for players and bots.
- [ ] Spawns are on the second tier, facing the middle.

## New map: Treadmill Tumble (survival)
- [ ] The belt carries you toward the open front edge, and gets faster over the round.
- [ ] You can't get off the sides or over the back wall; only the front edge drops you into the pit (and knocks you out).
- [ ] The three sliders cross the belt without dragging along it, and knock you back.
- [ ] The rest islands hold still, crumble after a moment, and come back about 4 s later.
- [ ] Nobody spawns on an island or in a slider lane.
- [ ] Bots walk against the belt; slower bots get carried off as it speeds up.

## New mode: Freeze Tag (Snowdrift Yard)
- [ ] With 3+ players (bots count), about one in five starts as a Froster with a blue glow; everyone else is a Runner. The hint says which you are.
- [ ] For the first 3 s nobody can be frozen.
- [ ] A Froster touching a Runner freezes them: they stop, an ice block appears round them, and the counter shows FREE and FROZEN.
- [ ] Standing next to a frozen Runner fills their thaw bar (hint) in about 2 s and frees them; stepping away drains it.
- [ ] A Froster can't thaw anyone; a frozen Runner can't move or jump.
- [ ] Freezing every Runner ends the round early and the Frosters qualify; otherwise at the bell the free Runners qualify and the rest are out.
- [ ] A frozen player who falls (or is moved) respawns still frozen; a free one respawns free.
- [ ] Bots: Froster bots chase, Runner bots run from Frosters and come back to thaw friends nearby. None of them teleport.
- [ ] Snowdrift Yard: nobody can leave over the walls; trees and the igloo block you, the needles don't; the ice patches are slippery; nobody spawns inside a tree or on ice.

## New map: Hedge Hollow (Freeze Tag)
- [ ] You can't see over or jump over the hedges; you can hop onto the fountain basin.
- [ ] The corner sprinklers throw you high enough to clear a hedge.
- [ ] The ring where everyone spawns is an open track with no hedge across it; nobody spawns inside a hedge.
- [ ] Nobody can leave over the outer wall.
- [ ] Bots don't stay stuck against a hedge for more than a few seconds.

## New map: Midnight Museum (race)
- [ ] The Watchman's eye and the wall lamps all show the same colour: green, then amber for about a second, then red.
- [ ] Stopping during amber is safe; still running a moment into red sends you back to your last checkpoint (start, checkpoint 1 or 2).
- [ ] Standing still in red, or turning the camera, never catches you. Jumping in place doesn't either.
- [ ] Right after being caught you aren't caught again straight away.
- [ ] Plinths and display walls block you; the statues and paintings don't. The display walls are too tall to jump.
- [ ] Falling off a plank respawns you at checkpoint 2.
- [ ] Nobody spawns behind the back wall or inside a plinth.
- [ ] Bots stop for red most of the time, sometimes late; they start again for green, weave the plinths, zigzag the gallery and cross the middle plank.

## New map: Lily Lagoon (Pad Grab)
- [ ] Every ring lily pad has one grab pad, and all 24 pads sit flat on their lily pads.
- [ ] Every gap can be jumped from a standing start; none can be walked across.
- [ ] Falling into the water respawns you on a lily pad, still in the round.
- [ ] The reed on the middle lily pad sweeps without hitting the flower or snagging.
- [ ] Bots hop between lily pads while wandering and when running for a pad, and don't keep falling in.
- [ ] As a final (1 to win), the last pad holder wins.

## New map: Meteor Meadow (survival)
- [ ] About 4 s after GO the first tile glows orange and a burning rock falls onto it; the tile disappears when it lands.
- [ ] Standing on a tile when it goes drops you into the pit and knocks you out.
- [ ] The explosion doesn't push or hurt anyone.
- [ ] Waves come faster and with more tiles as the round goes on, but at least 12 tiles are always left.
- [ ] Bots step off glowing tiles (slow bots sometimes don't) and never wander onto a gap.
- [ ] As a final, the last player standing wins.

## New map: Lighthouse Isle (crown)
- [ ] The gold circle starts on a rock and hops between the three rocks and three beach spots.
- [ ] The wave sweeps right across the island and back; it knocks you over if you don't jump it.
- [ ] Standing on a rock, the wave passes under you without touching you.
- [ ] You can hop onto a rock from a standstill.
- [ ] The lighthouse beam turns and doesn't block anyone; the tower itself is solid.
- [ ] Falling into the sea respawns you.
- [ ] Bots follow the circle onto the rocks and jump the wave (sometimes late).

## New map: Honey Hive (collection)
- [ ] Honey drops appear on the stair cells, in the puddles, on the queen's cell and round the floor.
- [ ] Each stair step is one easy hop; the top cells' drops can be reached.
- [ ] Standing in a honey puddle slows you right down; stepping out gives your speed back.
- [ ] The bee turns over the queen's cell and knocks you off it; it never jams.
- [ ] The hive wall keeps everyone in; nobody spawns inside a cell.
- [ ] Bots collect drops, climb the stairs a step at a time, and don't stay stuck against a cell.

## New map: Boombox Ballroom (Hot Bomb)
- [ ] The turntable spins smoothly, carries you round, and never jams or wobbles.
- [ ] You can hop onto the turntable; the bass pads bounce you up and away.
- [ ] Speakers knock you back; the wall keeps everyone in.
- [ ] Bombs pass on touch as in Bomb Bowl, including on the turntable.
- [ ] Bots chase and flee across the turntable and use the floor round it.

## New map: Skate Splat (team)
- [ ] Every ramp rises toward its funbox (low edge on the floor, high edge at the funbox top).
- [ ] Running over floor tiles, ramp wedges and funbox tops paints them your team's colour.
- [ ] The skateboard rolls along the middle lane between the rails and knocks you over; it never touches the floor or the rails.
- [ ] The grind rails are an easy hop; the low walls keep everyone in.
- [ ] Bots paint the funboxes as well as the flat.

## New map: Mushroom Grove (Freeze Tag)
- [ ] You can run through the hollow log from end to end without catching on the roof.
- [ ] Each tier of a stepped mushroom is one easy hop; you can reach the top tier.
- [ ] Giant mushroom stems block you; their caps are out of reach.
- [ ] Mud slows you while you stand in it and your speed comes back when you step out.
- [ ] The puffball pads throw you up for a look round; the wall keeps everyone in.
- [ ] Nobody spawns inside a mushroom or the log.
- [ ] Bots chase, flee and thaw as on the other Freeze maps, and don't stay stuck against the log.

## New map: Dodgem Derby (Pad Grab)
- [ ] All 24 grab pads sit flat in four rows of six; no car passes over a pad.
- [ ] The five cars run smoothly up and down their lanes, never jam, and knock you back when they hit you.
- [ ] You can wait for a car to pass and then dash across its lane.
- [ ] Nobody spawns on a pad or in a car's lane; the walls keep everyone in.
- [ ] Bots wander, run for lit pads when they light, and get bumped like players.

## New map: Pillow Fort (Crown)
- [ ] The gold circle shows on each spot in turn: bed, fort, couch, bookshelf corner, rug, toy chest corner. It sits flat on the bed and couch tops.
- [ ] You can hop onto the bed and the couch seat in one jump; the mattress pad bounces you.
- [ ] You can walk through the pillow fort end to end; the circle inside it only counts players inside.
- [ ] The pillow turns over the rug and knocks you; the toy car drives along the back wall, knocks you back and never jams.
- [ ] Nobody spawns inside furniture; the walls keep everyone in.
- [ ] Bots follow the circle onto the bed and couch and into the fort.

## New map: Orchard Rush (Collection)
- [ ] Apples appear beside the trees, on all three haystack tiers and in the corners, none inside a trunk.
- [ ] Trunks block you; the leafy tops don't.
- [ ] Each haystack tier is one easy hop; you can reach the top apple.
- [ ] Both barrels roll smoothly along their lanes, knock you back, and never jam.
- [ ] Nobody spawns inside the haystack or a tree; the fence keeps everyone in.
- [ ] Bots collect apples, climb the haystack a tier at a time, and get bumped by barrels like players.

## New map: Sky Garden (Hot Bomb)
- [ ] Every gap (centre to outer island, island to stepping stone) can be jumped from a run; none can be walked.
- [ ] Falling into the clouds puts you back on an outer island, still holding your bomb if you had one.
- [ ] The rake turns on the centre island, knocks you, and never jams.
- [ ] Bombs pass on touch as in Bomb Bowl, including mid-jump.
- [ ] Nobody spawns over a gap.
- [ ] Bots chase and flee across the islands, jump the gaps, and don't fall far more often than players.

## New map: Pendulum Pier (survival)
- [ ] All five hammers swing along the pier smoothly, never touch each other or a post, and knock you back hard.
- [ ] At about 17.5 s the outermost plank column each side glows red; at 20 s it drops and you fall through. The same at 38 s and 56 s, leaving a 16-wide strip.
- [ ] Falling into the sea is out.
- [ ] Nobody can stand on a piling or a gantry post after the planks drop.
- [ ] Nobody spawns in a hammer's path.
- [ ] Bots step off glowing planks, stay on the strip that's left, and get knocked by hammers like players.

## New map: Crystal Quarry (team, collect)
- [ ] Crystals appear on the floor, on both ledges and on the two middle steps; grabbing one scores for your team.
- [ ] Floor to step to ledge is two easy hops.
- [ ] Both mine carts run along their rails smoothly, knock you over, and never jam.
- [ ] The crystal clusters bump you; the rock walls keep everyone in.
- [ ] Nobody spawns in a cart's path or inside a cluster.
- [ ] Bots grab crystals, use the steps to reach the ledges, and get bumped by carts like players.

## New map: Bakery Bustle (race)
- [ ] The dough belt pushes you back toward the start; you can still run forward at full speed.
- [ ] The rolling pins slide across the belt, knock you, and never jam or leave the belt.
- [ ] Each cake tier is one hop; the baker's paddle turns over the top tiers without touching them.
- [ ] All three oven doorways are wide and tall enough to run through.
- [ ] Checkpoint 1 (z 62) and checkpoint 2 (z 110) both work; falling respawns you at the last one.
- [ ] The cooling slide speeds you downhill; the donuts bump you; the finish counts.
- [ ] Bots run the belt, climb the tiers, use a doorway and finish.

## New map: Bouncy Castle (Freeze Tag)
- [ ] Running over a spring pad pops you up a little; it doesn't throw you out of the castle.
- [ ] Running into a wall bounces you back into the castle.
- [ ] You can hop onto the hump; the towers block you.
- [ ] Nobody spawns on a pad or in a tower.
- [ ] Bots chase, flee and thaw as on the other Freeze maps.

## New map: Grand Clock (Pad Grab)
- [ ] 24 grab pads: 12 on the hour marks and 12 on the inner ring, all flat on the face.
- [ ] The minute hand is low enough to jump; the hour hand is higher and knocks you if you're in its way.
- [ ] The two hands never touch each other and never jam.
- [ ] The rim keeps everyone on the face; nobody spawns on a pad or in a hand's reach.
- [ ] Bots wander, jump the minute hand, and run for lit pads when they light.

## New map: Sushi Spin (Collection)
- [ ] The conveyor ring carries you round the counter in one direction and you can walk against it, slowly.
- [ ] Sushi shows up on the belt, the counter, the tables and the floor, and respawns after you grab it.
- [ ] The chef's knife turns on the counter and knocks you off if it hits you; it never jams.
- [ ] You can hop onto the tables (top 3 studs up) and the counter.
- [ ] Nobody spawns on the belt or the tables; bots wander, ride the belt and pick up sushi.

## New map: Sandcastle Siege (Crown)
- [ ] The gold circle starts on the keep and hops to the towers and the sand every 12 s.
- [ ] You can climb sand -> castle base -> keep and towers with normal jumps.
- [ ] The moat slows you down but never traps you.
- [ ] The four crabs scuttle along their lanes and knock you back; they never jam.
- [ ] The dunes keep everyone on the beach; nobody spawns in a crab's lane.
- [ ] Bots follow the circle onto the castle and fight for it.

## New map: Weathervane Hill (Survival)
- [ ] 6 s of calm, then the weathervane swings round and its lamp turns amber before each gust.
- [ ] The gust blows the way the arrow points, for about 4 s, with a red lamp; then calm with a green lamp.
- [ ] Each gust is a bit stronger, but you can always hold your ground by walking into it.
- [ ] Standing behind a stone wall or a boulder (so the wind pushes you into it) keeps you on the hill.
- [ ] Two gusts in a row never come from the same way.
- [ ] Blown-off players fall into the sea and are knocked out; bots feel the wind too.
