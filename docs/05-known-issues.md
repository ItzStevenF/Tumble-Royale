# Known issues and risks

Nothing below has been confirmed in Studio yet; these are the things most likely to need tuning or fixing when it is.

## Phase 1
1. **Not playtested.** All movement numbers are first guesses. Expect to tune `Config.Movement` after the first session.
2. **Dive uses the Humanoid `Physics` state.** Default Roblox animations won't show a dive pose; the body is tilted by an `AlignOrientation`. Custom dive/stumble animations arrive with the custom character (Phase 7). Check that the character never gets stuck lying down (there are safety timers: dive auto-recovers after 2.5 s, stumble after its time + 2 s in the air).
3. **Default avatars.** The brief wants original rounded characters (Blender). Until Phase 7, players use their Roblox avatars. R6 and R15 should both work (only HumanoidRootPart is assumed) but R15 is the target.
4. **Wind on the ground** is folded into the Humanoid's move direction. If it feels too weak or too strong, change `Strength` on the zone or `Config.Surfaces.Wind.DefaultStrength`.
5. **Knockback detection** is a per-frame overlap box (4.5 x 6 x 4.5 studs) around the root part on the client. Very fast thin obstacles could pass through between frames; if so, enlarge the box or add swept checks.
6. **Moving platforms** follow an AlignPosition target (Responsiveness 60). They may lag their sine path slightly; fine for gameplay, but a timed puzzle needing exact positions should use a different driver.
7. **Selene std is offline** (`roblox_offline.yml`): it knows Roblox globals but not every API member, so it won't catch misspelled Roblox properties. Studio's Script Analysis will. With internet access you can set `std = "roblox"` in `selene.toml` for full checks.
8. **No Luau type-checking was run** (luau-lsp/luau-analyze weren't available in the build environment). Open the scripts in Studio and check the Script Analysis window for warnings.

## Phase 2
1. **Not playtested.** The whole loop (lobby, intermission, intro, countdown, race, results, champion) has never run in Studio.
2. **Freezing anchors the HumanoidRootPart on the server** during the intro/countdown, and the client also zeroes WalkSpeed/JumpHeight. Check that players are released cleanly at GO and are not stuck anchored after a reset.
3. **Server teleports of client-owned characters** (`RespawnService.teleport` uses `PivotTo`). This is the normal Roblox approach, but watch for a player snapping back to where they were for a frame.
4. **Finish detection polls positions** 10 times a second. A player who passes straight through a thin finish volume between checks could be missed; the Warm-Up Dash finish volume is 4 studs deep plus a 1 stud margin, which covers normal speeds.
5. **Only one map exists** (Warm-Up Dash), so every round plays it. The rotation logic is unit-tested and starts mattering when Phase 3 and 4 add maps.
6. **No real matchmaking yet.** One server = one lobby. Private servers work with the same code. Cross-server matchmaking and reserved servers are Phase 8.
7. **Eliminated players wait in the lobby.** Spectating the remaining rounds is Phase 5.

## Phase 3
1. **Not playtested.** Spin City has never been run in Studio. Every distance below is a first guess from the movement numbers in `Config.luau` (walk 16-ish, jump height 7.6, gravity 170, bounce speed 95).
2. **Swinger hammers use a servo HingeConstraint** that chases a sine angle every frame. Watch for hammers that lag, jitter, or swing too weakly when a player is in the way (raise `Config.Surfaces.Swinger.Torque` or lower the amplitude).
3. **Sky Bridge bounce.** The pad at z 107 has to throw players up and forward onto the bridge that starts at z 116 (top y 12). If players hit the underside or fall short, move the pad or the bridge start. Players without forward speed will drop back onto the pad; that is intended.
4. **Moving parts near each other.** Sweepers, discs, the Turntable and hammers are placed so their sweep areas never touch each other or anchored parts. If one is moved, keep that rule or they will jam.
5. **The Turntable is a welded model** (disc plus six bumper posts). If the motor torque is too low with many players on it, it slows down; raise `Config.Surfaces.Spinner.DefaultTorque`.
6. **Saucer Hop discs** carry players round; the 5-6 stud gaps assume a running jump. Check that a normal jump clears them.
7. **Belt Lane walls** are pushed by `AlignPosition`; a crowd leaning on a wall should not stop it, but check.

## Extra maps (after Phase 10)
False Footing
1. **Not playtested.** Pad spacing (3-stud gaps, 9 studs between columns) is a guess; a sideways hop to the next column may be too long. Move `XS` closer together if so.
2. **A pad decides on first touch.** A diving player's arm brushing the edge of a pad counts as stepping on it. That's intended (it's how you test a pad), but check it doesn't feel unfair.
3. **Bots only see what players see**, so early bots often fall; later ones follow footprints. If bots almost never finish, raise their footprint-following in `BotLogic.choosePad`.
Wall Panic
1. **Not playtested.** Wall speeds (3.4 s and 2.6 s) and the wave timing are guesses.
2. **Riding a rising wall** lifts you 10 studs; jumping off the top may land you on the next row or off the side. Check it's fun, not frustrating.
3. **Bots have no plan for gaps**; they sidestep raised walls and hop when stuck. Watch for bots pinned against a wall for a long time.
4. **45 physics-moved blocks** on one map. Check server FPS with F3 during a full round.
Crown Rush and Crown mode
1. **Not playtested.** Goal (15 s), hop time (14 s), circle size and the crowd rule are guesses.
2. **Qualified players stay on the island** and can still push others (they no longer count toward crowding). If that feels mean, send them to the lobby on qualifying.
3. **At time up only people with some crown time qualify**, so a round can end with fewer qualifiers than planned.
4. **Bots walk straight at the circle**; a 3-stud terrace is a "low" obstacle they jump, but watch for bots stuck against a terrace side.
Ice Breaker
1. **Not playtested.** Ice friction (0.12), crack width and wave timing are guesses. If the pond empties too fast, raise `SLOW`/`FAST` or lower `MAX_SHARE`.
2. **Slabs shake by moving their CFrame** for 1.8 s. Someone standing on one may jitter slightly; that's part of the warning, but check it isn't nauseating.
3. **The snow island never breaks**, so a crowd can camp there; the sweeper is meant to stop that. If rounds stall, add a second sweeper or shrink the island.
4. **Bot change for every survival map:** bots now drop a target whose ground is gone or marked `Cracked`. Check Last Tile and Jump Frenzy bots still behave.
Factory Frenzy
1. **Not playtested.** Belt speeds (7 / 11 / 9) and press timing are guesses. The middle dock belt at 11 is about half your top speed; if it feels like running in place, lower it.
2. **Crates hover 0.2 studs above the belts** so the belts don't drag them. If they still catch, raise them a little.
3. **Press heads are Knockback parts that move.** Standing under one as it comes down knocks you sideways (no squashing). Check it never pins someone against the belt.
4. **Bots on the press belt** steer against the push automatically (they aim at a point), but slow bots may get pushed off often.
Wind Tunnel
1. **Not playtested.** Wind strengths (12 cross, 16 head, 9 turning) and the gust timing are guesses. Tune the constants at the top of `Maps/WindTunnel.luau`.
2. **Bots now feel every WindZone**, including the one in the test arena. Before this change they ignored wind. Check bots in the test arena and that bot speed is right again after leaving a wind zone.
3. **Wind is drift added to your own walking**, so standing still in a crosswind slides you off the bridge. That's intended; check it feels fair with the 0.8 s amber warning.
4. **Fan blades spin on the server** by changing their CFrame every frame (7 fans, 14 blades). If it looks choppy for players, move the spin to a client script.
5. **The Turnabout arrow** points where the wind blows. Check it matches what you feel.
Space Scramble and the LowGravity tag
1. **Not playtested.** Gravity 0.55 and the 8-12 stud gaps are worked out on paper (jump about 25 studs, 14 high). If jumps feel too floaty, raise `GRAVITY` in the map.
2. **The lift is a VectorForce the client adds** to its own character. If an exploiter removes it they only get normal gravity, which is harder, so it's not a cheat risk. Check it turns off as soon as you leave the zone and after respawning.
3. **Bots get the same lift on the server.** Watch for bots jumping too early at the long gaps; they now look up to 20 studs ahead for a landing in low gravity.
4. **Star tiles come back after 3 s.** If the bots and players behind keep getting stuck waiting, lower `Respawn`.
Weathervane Hill
1. **Not playtested.** Wind strength is a drift speed: gusts start at 6 studs/s and grow by 1.2 to a cap of 15, under the 16 walk speed. Check the late gusts feel hard but fair; tune `GustLogic.DEFAULT` if not.
2. **Bots don't seek shelter.** They feel the wind and some will blow off. If too many go early, give bots a bigger margin or slow the strength growth.
3. **The wind box covers the air past the edge too,** so a blown player keeps drifting until they fall. That's intended.
Sandcastle Siege
1. **Not playtested.** The crabs are no-collide Knockback movers. One circle spot, (0, -20), sits on the south crab's lane on purpose; if it feels unfair, move it to (0, -24) or slow that crab.
2. **The moat is Sticky (0.5 speed)** and you cross it to reach the castle. Check bots don't stall in it, and that the circle on the keep isn't too hard to reach in 12 s.
3. **The tower tops are 4.5 above the base.** That's inside the jump, but check bots manage it on their first try often enough.
Sushi Spin
1. **Not playtested.** The belt is 16 Conveyor segments in a ring, each pushing along its own tangent. Check it carries you smoothly round and doesn't jerk at the joins or fling you off the outer edge.
2. **Sushi on the belt sits still while the belt moves you.** Pick-ups are anchored, so riding the belt past them is fine; check they're easy enough to grab at Speed 8.
3. **The counter sushi sits under the chef's knife** on purpose. If it's too punishing, move those two spots to the counter's edge or slow the knife (speed 0.7).
Grand Clock
1. **Not playtested.** Two sweepers share the centre at different heights (bars 0.8..2.4 and 3.8..5.4 up). Check they never touch and neither jams.
2. **The hour hand is too high to jump**, by design. If it feels unfair, slow it (speed 0.3) or shorten it.
3. **The minute hand's tips pass 1.2 studs from the spawn ring.** Harmless during the start freeze; if people get knocked at the start, shorten the hand to 48.
Bouncy Castle
1. **Not playtested.** The walls are Knockback parts (Force 30, Up 8), and knockback pushes you away from a part's centre, so the walls are built in 4-long pieces (64 in all) to push you back into the castle. Check you don't get pushed along a wall.
2. **Spring pads are power 35**, a small pop. If they make catching people too random, lower the power or remove the four diagonal pads.
Bakery Bustle
1. **Not playtested.** The dough belt pushes back at Speed 6. If it's a crawl for slower players or bots, lower it to 4.
2. **Rolling pins knock you back by overlap** and never collide; on a backward belt a knock can send you a long way back. If that feels harsh, lower their Force.
3. **The doorway route point has spread 1.5**, so bots all use the middle doorway. That's a bottleneck on purpose; if bots pile up there, give them a second route option.
Crystal Quarry
1. **Not playtested.** The ledges are 4 up with a 2-high step in front, so two hops. If bots don't use the steps, add a fourth step per side or lower the ledges.
2. **Carts knock you back by overlap** (Force 40, Up 16) and never collide, so they can't jam.
3. **Half the crystals are on the ledges**, so a team that camps a ledge does well. That's intended; if it's too strong, move two ledge spots to the floor.
Pendulum Pier
1. **Not playtested.** The hammers (Force 70, Up 26, the default) may throw people off too easily on a 16-wide pier. If late rounds end in seconds, lower the hammers' Force or slow their period.
2. **Gantry posts over the planks that drop (x +-12 and +-14) are no-collide**, so nobody can wait out the round on top of one. That means you can walk through them before the drop; they're scenery.
3. **Every hammer is unanchored and swings along z**; heads stay at least half a stud apart in x so they can't hit each other. Check none jams on a post.
Sky Garden
1. **Not playtested.** It's the only Hot Bomb map with no wall. Gaps are 5 studs (centre) and about 3 studs (stepping stones); if too many people fall, shrink `OUTER_RADIUS` or `STONE_RADIUS`.
2. **A fall respawns you on a spawn island and you keep your bomb** (Bomb:onFall). If falling turns out to be a good way to escape a chaser, that's worth a rethink in Bomb.luau.
3. **Bots wander toward points over the gaps** (same as Lily Lagoon) and rely on `botHopGaps` to jump. Watch for bots that keep falling.
Orchard Rush
1. **Not playtested.** Tree tops are no-collide, so you can see apples under them from above but the camera may sit inside the leaves near a tree. If that's annoying, make the leaves more transparent.
2. **Barrels knock you back by overlap** (Force 40, Up 16) and never collide, so they can't jam on the fence or trees.
3. **Apples beside the middle-line trees sit 3.5 studs from the trunk**; check none is hidden inside a trunk.
Pillow Fort
1. **Not playtested.** The bed and couch tops are 3 studs up (jump height is 7.6), so one hop. If bots miss the hop when the circle moves there, lower them to 2.5.
2. **The fort spot is a tunnel 6.5 wide**, so one or two players can block it. That's the idea; if it makes the fort spot too easy to hold, shorten `crownMoveEvery` or drop the spot.
3. **The pillow sweeper's tips pass 2 studs from the nearest spawns** (x +-10). Harmless during the start freeze; if it knocks people at the start, move those spawns out.
Dodgem Derby
1. **Not playtested.** Cars are no-collide and knock you back by overlap (Force 45, Up 18). If a car feels unfair right as the pads light, slow the lanes (`LANES` periods).
2. **Spawns sit 1.5 studs from the pads either side.** If people spawn touching a pad, move the spawns or widen the grid.
3. **Bots don't time the lanes**, so they get bumped more than a careful player. That's on purpose; if it makes bots far too weak here, it's a BotBrain change, not a map change.
Mushroom Grove
1. **Not playtested.** The log is 6 wide and 6.5 high inside; if characters catch on the roof, raise the roof and sides together.
2. **The log's walls split the middle**, so a chasing bot can stall against one for a moment (like the hedges in Hedge Hollow). Watch for bots stuck there.
3. **Mud uses SpeedFactor 0.5.** It slows Frosters as much as Runners; if it makes the centre a trap, raise it.
Skate Splat
1. **Not playtested.** 144 tiles; the funbox tops and ramps are 16 of them, so they're a bonus, not the whole game.
2. **Ramp direction depends on how a WedgePart faces.** The code assumes the sloped face is the wedge's front (low edge outward). If the ramps rise the wrong way in Studio, change `outward` to `-outward` in the ramp loop.
3. **Team paint finds your tile by a ray straight down**, which should hit the wedge's slope. Check you paint the ramps while running up them.
Boombox Ballroom
1. **Not playtested.** The turntable turns at 0.55 rad/s; at its edge (11 studs out) that's about 6 studs/s sideways. If it throws people around too much, slow it.
2. **The turntable floats just above the floor** (underside 0.1 up) so the spinning part never rubs; its top is a 1.6 hop. Check you can step or hop on easily.
3. **Bass pads (power 45) are an escape**, not a trap; if they throw you into a speaker too often, move them in.
Honey Hive
1. **Not playtested.** Honey slows you to 0.45 of your speed; stair steps are 2 studs each. If the puddles feel like a trap, raise `SpeedFactor`.
2. **Bots climb one step at a time** (they only pick drops up to 4 studs above them). A bot that heads for the middle cell from the wrong side meets a 4-high side; it should hop up, but watch for bots stuck against the cells.
3. **The bee is a sweeper on the queen's cell**, clear of the cell top. The queen's drop sits under its path on purpose.
Lily Lagoon fix
1. **The flower in the middle no longer collides**, so the reed (an unanchored spinning bar) can't jam against it.
Lighthouse Isle
1. **Not playtested.** The wave is 2 high and crosses the island every 7 s each way, Force 35. If it knocks people into the sea too often, lower its Force or slow it (the period is 14).
2. **The wave doesn't collide** (it's an unanchored moving part, and anything solid in its way would jam it). Knockback is checked by overlap on the client, so it still knocks you. Check it really passes through the lighthouse and rocks without stopping.
3. **Rocks are 2.5 high, just above the wave.** Check you can hop up from a standstill and that the wave really doesn't touch you up there.
Meteor Meadow
1. **Not playtested.** Warning 1.6 s, waves every 3.2 s down to 1.4 s, one more tile every 15 s: all guesses. If the round ends too early or too late, change `MeteorLogic`.
2. **Meteors move by setting their position every frame on the server** (at most a few at once). If they look choppy, move the animation to the client.
3. **The explosion is only for show** (no push, no harm). If you'd like a knockback near the landing, add a `Knockback` zone for a moment instead of using the explosion's blast.
4. **Bots step off glowing tiles** after their reaction time, so slow bots sometimes don't make it. That's intended.
Lily Lagoon
1. **Not playtested.** Gaps are 3.5 to 5 studs; `padGrab` is 6 s (5 on the flat maps). If almost nobody reaches a pad in time, raise `padGrab`.
2. **Bots jump gaps here** because of `botHopGaps`. Watch for bots jumping into the water over and over; if they do, the gap check in `BotBrain._reflexes` may need a longer look-ahead for small islands.
3. **The pond respawns you on your spawn lily pad**, which might be one that's already claimed. That's fine: you still have to find a free one.
Midnight Museum
1. **Not playtested.** Timings (amber 0.9 s, red 2 to 3.5 s, green 1.5 to 5 s) and the 4 studs/s limit are guesses. If people are caught when they think they stopped, raise `GRACE` or `MOVE_LIMIT` in `StatueLogic`.
2. **The server reads your speed from your character**, which your own client moves. With lag the server sees you a little late, so a player on a slow connection could be caught just after stopping. The 0.35 s grace is meant to cover that; check it with a laggy test client.
3. **Falling off a plank in the red** sends you back too (through the pit), so it isn't extra punishment; being caught only ever sends you to your last checkpoint.
4. **Bots get caught sometimes on purpose** (a missed amber). If too many bots get stuck near the start, lower their reaction times or raise the green length.
Hedge Hollow
1. **Not playtested.** Sprinkler power 65 should throw you about 10 studs up, over the 6-high hedges. If you can't clear them, raise the power.
2. **Hedges can block a chasing bot** for a moment: bots steer straight at what they chase. A wander target lasts a second or two and stuck bots hop and sidestep, so they shouldn't stay stuck, but Froster bots may be weaker here than on Snowdrift Yard. That's acceptable (it favours runners who use the corners).
3. **Thaw time is 2.5 s here** (2 s in the yard), because hiding is easier. Tune `thawTime` on the map.
Freeze Tag and Snowdrift Yard
1. **Not playtested.** Freeze range 4, thaw range 5 and thaw time 2 s are guesses. If Frosters never win, raise `freezeShare` or `thawTime` on the map; if they always win, lower them.
2. **A frozen player's root is anchored on the server.** The client may still try to move it for a moment (network ownership); check frozen players don't jitter, and that they move again straight after thawing.
3. **Bots read only `FreezeRole`**, which players see as the glow and the ice. Runner bots thaw a friend only within 26 studs and after a reaction delay, so a lone runner far away may stay frozen; that's intended.
4. **The ice block doesn't collide.** If players want it solid (to hide behind), make it collide and push the thaw range out to 6.
Treadmill Tumble
1. **Not playtested.** Belt speed 8 rising to 15 over 75 s is a guess (run speed is about 23). If nobody ever falls, raise `BELT_MAX`; if everyone falls in the first minute, lower it.
2. **The belt is one Conveyor part** whose speed start() changes in 0.25 steps. If players feel a jolt at each step, make the steps smaller.
3. **Bots walk against the belt** because the map sets `botKeepMoving`. If they still drift off too early, move `botArea` further back.
Temple Tiles
1. **Not playtested.** 144 stones across four tiers; sled speed (6 s per trip) and the sun bar's speed are guesses.
2. **The sleds sit 0.1 above the stones** so they slide without rubbing; if they wobble, raise them a little.
3. **The bottom ring holds over half the stones**, so the sleds guard most of the score. If one team camps the top, shrink the bottom ring or add stones up top.
Pearl Reef
1. **Not playtested.** Water gravity 0.55, jellyfish power 50 and the current's strength 9 are guesses. The towers are 9 high; if players can't reach them from the jellyfish, raise `PAD_POWER`.
2. **Bots skip the tower pearls** (the collect plan only picks pearls up to 4 studs above a bot). That's on purpose: the towers reward players who learn the jellyfish.
3. **Low gravity makes knockback carry further.** If the eel throws people over the rim too often, lower its speed or the rim's gap.
Seesaw Showdown
1. **Not playtested.** The first map where a whole arena is one Tilter (a Model with welded rails and barrels). If the physics jitters with players on it, try a smaller `TILT`, a longer `PERIOD`, or drop the welded barrels.
2. **Spawns float 4 studs above the board** so a tilted board never traps anyone inside it. Players drop a little at GO and on respawn.
3. **The board isn't slippery.** If the tilt feels too gentle, try tagging the board Slippery with a mild Friction (around 0.4) so people slide downhill.
Clockwork Crown
1. **Not playtested.** Hand speeds (0.35 and 0.8 rad/s), the 12 s hop and a 15 s goal are guesses.
2. **The minute hand's bottom is 4.1 above the floor,** like Jump Frenzy's high beam: you have to dive under it. If players clip it while standing, raise it a little in `hand(...)`.
3. **Both hands start still** and get their speed at GO (`start`), placed between spawn spots so nobody spawns inside one.
Rooftop Rush
1. **Not playtested.** The air vents (Power 70) must lift you over a 9-stud wall from a run-up; if people bonk the wall, raise `VENT_POWER` or move the vents (`VENT_Z`) back a little.
2. **Wrecking balls** are hammers with a round head; their crane towers stand in the street outside the roof. Check the swing reaches across the 24-wide roof but not past it.
3. **Cradles** slide 10 studs each way and are 10 wide, so they always cover the middle line. Bots go straight down the middle and will sometimes jump onto a cradle's edge and slip.
4. **Bots all use the middle vent.**
Pinball Palace
1. **Not playtested.** Bumper force 55, flipper speed 1.2 and the shorter roam (4 to 7 s) are guesses. If the flippers make pads impossible to hold, slow them down.
2. **Spawns sit at radius 34,** close to the walls, to stay clear of the corner bumpers. Check nobody spawns stuck.
Pad Grab mode and Party Plaza
1. **Not playtested.** Roam 5 to 8 s, grab 5 s and a quarter of players missing out per call are guesses. A 24-player round needs about 4 calls; the final (target 1) about 6. If it drags, raise `padCut`.
2. **One pad each, closest first.** Two players landing on a pad in the same 0.1 s tick: the one nearer the centre gets it. Being knocked off frees the pad. Watch whether diving onto a held pad feels fair.
3. **No music yet.** The roam phase is shown by the pads drifting through colours and the hint text. A real music cue (one that stops at the grab) would read better; use an original or licensed sound.
4. **Bots stand still on their pad,** so the sweeping bar can knock them off. That's intended; slower bots sometimes reach a pad that was just claimed and have to look again.
Bubble Bath Bash
1. **Not playtested.** Slide friction 0.15, sponge bounce 42, bubble gravity 0.45 and the plug speeds are guesses. If the slide is too fast to steer round the ducks, raise `Friction` on `SoapSlide`.
2. **Sponge Steps**: each bounce carries you about one row. If players keep landing in the gaps, lower `SPONGE_POWER` or move the rows closer (`SPONGE_ROWS`).
3. **Bobbing bubble pads** use `MovingPlatform` with Axis "X", because a flat cylinder's own X axis points up. Check pads 2 and 4 move up and down, not sideways.
4. **Bots** jump the bubble gaps with their low-gravity reach; watch for bots that miss a bobbing pad every time.
Shade Shift
1. **Not playtested.** Countdown (5 s down to 2.5 s), 2.5 s drop and colours in play (3 rising to 6) are guesses. Watch that the last calls are hard but fair.
2. **Colour-blind players**: the board writes the colour's name too, but the tiles only show colour. If testers struggle, add a small symbol per colour on each tile.
3. **Board text updates on the server** (once a second changes). Fine for one board; move it to the client if it ever stutters.
Raft Riot
1. **Not playtested.** Raft tilts (6 and 9 degrees), wind strength 9 and the 9 s wind cycle are guesses. If nobody ever falls, raise `WIND_STRENGTH`; if everyone falls at once, lower it or widen the rafts.
2. **Spawns sit on rocking rafts.** Check players land on the raft cleanly at the start (rafts may already be tipped).
3. **Bots jump the gaps** with their usual gap reflex; watch for bots walking off a raft edge that is tipped down.
Firefly Field and the Team collect objective
1. **Not playtested.** 9 fireflies out at once, 1.5 s to come back and 75 s are guesses. With big teams the counter may climb fast; that's fine, only the order matters.
2. **Collection mode now uses `Util/StarField.luau`** for its stars (same behaviour, moved code). Retest Star Catcher and Comet Hill after pulling this.
3. **Team scores are per pick-up, not per player**, so a team with more members has an edge; `TeamLogic.assign` keeps teams within one player of each other.
Spotlight Stage
1. **Not playtested.** Blackout timing (6 s easing to 2.5 s), wedge size (44 degrees) and the curtain calls at 40 s and 75 s are guesses. If rounds end too fast, raise `SLOW`/`FAST` or narrow `BLACKOUT_HALF_WIDTH`.
2. **Tiles overlap a little at their inner edge** (each is as wide as its slice's outer edge so neighbours meet without gaps). Same-height overlaps can flicker; if it shows, shrink `width` slightly in `StageLogic.layout`.
3. **New bot reflex:** bots standing on floor that is about to go (Danger or Cracked) step off after their reaction delay. This also changes Ice Breaker and Jungle Jump bots a little; check they still look natural.
Comet Hill
1. **Not playtested.** Goal 7 with 8 stars out at once is a guess for 2 to 24 players. Watch whether the summit stars are too hard to grab under the long sweeper.
2. **Bots hop up the 2-stud steps** with their usual "something ahead, jump" reflex; check they don't stall at a step edge.
Frosty Fuse
1. **Not playtested.** Ice plus fast belts may make chasing too hard; if holders can never catch anyone, lower `BELT_SPEED` or take the `Slippery` tag off the rink.
2. **Bots on ice** steer the same way as on normal floor and will overshoot turns, which is fair (players do too) but may look clumsy.
Crown Carousel
1. **Not playtested.** The crown spots on the sweeper centres are meant to be hard to hold (you jump the bar every turn); if it feels unfair, slow the sweepers or move those spots a little off-centre.
2. **The carousel spot is on a spinning disc**, which carries you round. Bots steer back into the circle, but watch that they don't slide off it.
Splash Square
1. **Not playtested.** Roller speeds and lanes are guesses. If the rollers make painting feel hopeless, lengthen their `period` in `LANES`.
2. **Rollers are unanchored moving parts** (MovingPlatform) driven along x. They never cross each other's lanes, but watch that a player squashed against the fountain or another player doesn't stop one.
3. **Bots paint by wandering**, as in Color Clash; they rely on their reflexes to step out of a roller's way.
Collection and Star Catcher
1. **Not playtested, and a brand new mode.** Goal 8 stars, 10 on the map at once, 2 s to come back and a 90 s limit are guesses. With 24 players, stars may run short; raise `collectAtOnce` or lower `collectGoal`.
2. **Stars bob on the server** (their Position is set every frame; at most 10 parts). If it looks choppy, move the bob to the client.
3. **Bots only go for stars they could walk to** (no more than 4 studs up or down), so ledge stars are for players. Watch that bots use the bridges (`botVia`) and don't walk off the islands.
4. **Grabbing is by distance (3.5 studs)**, checked every 0.1 s. A very fast player could run past a star between checks; if that happens, lower `TICK` in `GameModes/Collect.luau`.
Hot Bomb and Bomb Bowl
1. **Not playtested, and a brand new mode.** Pass range (4.5 studs), the 0.6 s hold before passing, the 1.5 s no-pass-back, and the 60 s fuse are guesses.
2. **The bomb is welded over the head** (Head, or 4 studs over the root if there's no Head). Check it shows on players and bots, follows them, comes back after a respawn and disappears when passed.
3. **Bots chase and flee** with `BotBrain._bomb`. Watch that holders don't all pile on one player, and that fleeing bots don't get stuck on the rim wall or the crates.
4. **The round only ends when time runs out** (or nobody is left to pass to). If 60 s feels long, lower the map's `timeLimit`.
5. **Explosions are cosmetic** (no blast pressure, no joints broken). If Roblox's explosion sound or effect feels too loud, swap it for a particle burst.
Championship Mountain
1. **Not playtested.** It's the longest course (about 330 studs and 32 up) with a 220 s limit; the wind strength (10 on an 8-wide ridge), hammer timing and piston bob are guesses. It's only picked for finals, so check it's hard but finishable.
2. **Pistons are MovingPlatforms on the Y axis** (±1 stud every 2.4 s). Check players standing on one aren't jittered, and that bots manage the 2-stud steps while they bob.
3. **Gale Ridge reuses Wind Tunnel's timing** (WindLogic.cross), so bots feel the same gusts. The ridge has no rails, so expect weaker bots to be blown off; that's the point of a final.
Toybox Trouble
1. **Not playtested.** Block heights (0 to 4), the 3-stud gaps, car speeds (2.4 to 3.8 s per trip) and the mattress bounce (50) are guesses.
2. **The whole mattress is a Bouncy part**, so you bounce on every landing. If bots or players lose too much control, lower `MATTRESS_POWER` or make the mattress a normal floor with a few bounce pads.
3. **Train wagons and toy cars are MovingPlatforms** that hover 0.1 above the floor or track. If one jams on something, check nothing overlaps its path.
Jungle Jump
1. **Not playtested.** Log spin (1.3 rad/s), the 3-stud gaps between logs, the spike cycle (4 s: 1 s glow, 1.4 s spikes up) and the idol swings are guesses.
2. **Logs are physics parts on hinge motors.** If players stick to a log and get carried round, lower `LOG_SPEED`; if logs wobble, raise `Config.Surfaces.Spinner.DefaultTorque`.
3. **Spike stabs are checked by position, not by touch**, and only while the spikes are up. Check a stab never hits someone standing on the plain floor between the hall and the checkpoints.
4. **Bots now treat any floor with the `Danger` attribute as a gap** (BotBody.groundAt). Only Jungle Jump sets it today. Watch that bots jump over or wait at glowing tiles and don't freeze when the tile under them starts glowing.
Volcano Run
1. **Not playtested.** The lava's start (12 s), speeds (3 rising to 7 studs/s) and the vent and rock timings are guesses. At these numbers the lava reaches the Crust about 50 s after GO; tune `FLOW` in the map if rounds end too early or too late.
2. **Fire columns throw you up 75 and out 18.** On the Ash Fields the rails are only 2 tall, so a column can throw you into the lava (you're out). If that's too harsh, lower `Up` or raise the rails.
3. **Fire columns and rock circles are moved by the server** (fire columns jump between underground and the vent). Bots don't read the vent glow or the circles, so expect weaker bots to get caught; that's intended.
4. **Crust tiles never come back**, so the last runners find holes. Check that a big lobby still has a way through.
Candy Catastrophe and the Sticky tag
1. **Not playtested.** Syrup at 0.45 and caramel at 0.55 of run speed are guesses; the swamp is 54 studs long, so wading it takes about 5 s.
2. **Sticky lasts while airborne** after leaving a sticky floor, so hopping doesn't dodge it; landing on a normal floor or a gumdrop clears it. Check that feels right.
3. **Gumdrops are bounce pads 0.3 above the syrup.** Bouncing from one gives full speed in the air. If the swamp is too easy, space them farther apart.
4. **Gummy blocks are moving Knockback walls.** Check two blocks in a row never touch (they're 1 stud apart front to back).
Pirate Panic
1. **Not playtested.** Ship speeds, the 4-stud gaps between rows, cannon timing (3.2 s down to 1.8 s) and the deck's roll (5 degrees) are guesses.
2. **Ships are physics-moved models** (hull plus welded bow, stern, mast and sail). Check riders move with the ship and don't slide off at the turn-around, and that the welded parts don't wobble.
3. **Cannonballs bounce on a rolling deck.** Check they cross the deck and fall off the far side rather than piling up; there's a cap of 12 at once and each lasts 6 s.
4. **Bot change for every race map:** at a gap, a bot now looks 5, 7 and 9 studs ahead and patient ones wait if there's nothing to land on yet. Check bots don't stall at long gaps on other maps (they re-decide every half second and eventually jump anyway).

## Phase 10
1. **Not playtested.** The movement check numbers (`Config.Validation`) are guesses. Fast legal moves we haven't thought of (a strong bounce pad sideways, a conveyor plus wind, a big knockback) could be flagged and pulled back. Set `Enforce = false` to only log while tuning; watch Output for `[MovementValidator]` lines.
2. **Bad lag can cause a pull-back.** A player whose connection stutters badly may catch up faster than `TeleportSpeed` allows over more than `MinTeleportDistance`. Raise those two if it happens to honest players.
3. **New server moves must announce themselves.** Any code that moves a character on the server must go through `RespawnService.teleport` or call `MovementValidator.expectMove(player, target)` first, or the player gets pulled back.
4. **Only race finishes are protected.** Survival and team rounds have no position-based win to steal, so a flagged player there is only pulled back.
5. **Kicking is off.** Persistent cheaters are only slowed down. Turn on `KickStrikes` after looking at live logs.
6. **PerfService only warns.** It doesn't lower detail or remove parts by itself. Food Avalanche's rolling food is the most likely map to show low server FPS.
7. **No client performance settings yet** (for example fewer particles on phones).

## Phase 9
1. **Team sizes vs the round plan.** One whole team goes out, so a team round can let a few more or fewer through than planned (24 players: 3 teams of 8, so 16 go through, as planned; odd counts drift). Later rounds adapt, but check the match still ends with one champion.
2. **Painting is checked 6 to 7 times a second** with a short raycast under each contestant. Fast runners can skip a tile now and then. Tiles under a jumping player are painted when they land.
3. **Highlights.** Each contestant gets a `Highlight` for their team colour. Roblox only draws about 31 highlights at once; with 24 contestants that's fine, but don't add highlights elsewhere during team rounds.
4. **Bots paint by wandering.** In Color Clash bots roam the floor and paint where they walk; they don't hunt for the other team's tiles.
5. **Food Avalanche physics.** Food rolls under normal physics, so how fast it goes and where it bounces depends on the hill and crates. It may bounce over the side rails or bunch up behind a crate; tune `PUSH_SPEED`, sizes and the drop rate at the top of the file. Players walking into food get the `Knockback` push.
6. **Tilt Trouble balance.** Rocking amplitudes and gap widths are first guesses. A plank tilted at its steepest may slide players off. Bots don't wait for a platform to level out.
7. **Hat shapes are guesses.** Cupcake Cap, Snack Stack, Sun Visor and Pennant Cap are built from offsets around the head like the earlier hats; check they sit right and don't poke through the face.

## Phase 8
1. **Bot routes are first guesses.** The points in each map's `botRoute` were worked out from the build code, not watched in Studio. Expect bots to bump walls, hesitate at the Spin City discs, miss Slime Escape's moving ferries, and fall more than they should. Tune points, `spread` and `Config.Bots` after watching a few rounds.
2. **Bot animations use standard Roblox R15 animation ids** (`Config.Bots.Animations`). Check they load; if a bot slides without moving its legs, swap in your own animation ids.
3. **Bots can't dive** and don't feel wind zones (no map uses wind yet). They do get conveyors (physics), knockback and bounce pads (mirrored on the server).
4. **Server cost.** Each bot raycasts a few times per think. 20 bots should be fine; watch the server's script time in the Developer Console. Lower `Config.Bots.FillTo` or raise `ThinkInterval` if needed.
5. **No cross-server matchmaking.** Roblox fills public servers by itself and bots cover quiet times. A real queue across servers (MemoryStoreService + TeleportService) is not built.
6. **Invite prompt** only works in a live game, not always in Studio. The FRIENDS panel then says invites aren't available.
7. **Bots in the results.** Your placement counts bots, so "14th of 16" may include bots; rewards use the same placement.

## Phase 7
1. **Saving needs API access.** In Studio turn on "Enable Studio Access to API Services" on a published place. Without it you play with unsaved data (by design).
2. **UniformLook removes avatars.** Everyone looks like a jelly-bean in their chosen colours. Set `Config.Appearance.UniformLook = false` to keep Roblox avatars (cosmetic colours then only tint the body parts).
3. **Hats are made of parts**, not meshes, so they're simple shapes. Sizes and offsets are guesses for R15; check them on a real character. The propeller doesn't spin.
4. **All-time leaderboard is empty in Studio** until crowns have been saved, and OrderedDataStore updates can take a minute to show.
5. **Challenges use UTC days and Monday-start UTC weeks**, so "today" rolls over at 7 pm Eastern.
6. **No purchases with Robux.** Coins are earned only by playing. A Robux shop (developer products) needs Steven's decisions on prices and is not built.

## Phase 6
1. **Not playtested.** No menu, loading screen or results card has been seen on a real screen. Sizes and text fit are best guesses; adjust offsets in `MenuController` / `ResultsController` after a look in Studio (try the phone and tablet emulators).
2. **You now have to press PLAY.** In Studio this means: open the game, press PLAY, wait for the 20 s countdown. Set `Config.Match.RequireReady = false` to skip it while testing other things.
3. **Gamepad:** the menu selects PLAY when it opens with a gamepad, and B goes back. To reopen it on a gamepad, use Roblox's UI navigation (Select button) to reach the MENU button; there's no dedicated gamepad button yet.
4. ~~Settings are not saved between sessions until Phase 7.~~ Fixed in Phase 7.
5. **Loading screen colours are copied** from `Ui/Theme.luau` because ReplicatedFirst runs before shared modules are guaranteed to exist.
6. **E is both Dive and "next player"** while spectating; spectating takes priority, so you can't dive in the lobby while watching. That's intended.

## Phase 5
1. **Not playtested.** Spectating, placement text, the crown and confetti have not run in Studio.
2. **No sounds anywhere yet.** Sounds need uploaded audio asset ids; the code has no placeholders that point at other games' audio. Add them in Phase 6/7 once Steven has uploaded original sounds.
3. **Spectating moves only the camera.** Your own character still stands in the lobby and still takes movement input. That's harmless, but if it feels odd, disable controls while spectating.
4. **Streaming:** `ReplicationFocus` is set on the server for whoever you watch. If StreamingEnabled is off this does nothing (fine). If it is on and far parts of the arena still pop in, raise `StreamingMinRadius`.
5. **Crown** is welded to the Head. Accessories or big hats may overlap it; the crown is non-colliding and massless so it can't affect movement.
6. **Confetti** uses Roblox's default particle texture tinted in five colours. Swap in an uploaded confetti texture later for a nicer look.
7. **Knockout places are approximate** when several players drop in the same instant (they get consecutive places in the order the server handled them).

## Phase 4
1. **Not playtested.** None of the four maps or the Survival mode has run in Studio. Survival logic is unit tested with fake players.
2. **Knocked-out players go straight to the lobby** (survival rounds and Slime Escape). Watching the rest of the round is Phase 5.
3. **Crumble detection** looks for tiles in a small box under each character's feet 10 times a second. A player sprinting may cross part of a tile between checks without dropping it; that is fine for gameplay, but check that standing still always drops your tile.
4. **Door bursts** unanchor the door and throw it; it stops colliding at once. Watch for doors hitting players on their way out (they shouldn't, CanCollide is off).
5. **Slime Escape speeds** (slime starts after 10 s, rises 0.55 studs/s, stops at y 38) are guesses. If nobody gets caught, raise the speed; if nobody finishes, lower it.
6. **Jump Frenzy high beam** relies on diving to get under it (bottom of the beam is 4.1 studs above the stage). If the dive pose is taller than that in practice, raise the beam a little.
7. **Last Tile timer**: with few players the top floor may last the whole 2:30, so everyone qualifies. Shorten `timeLimit` or the tile `Delay` after testing.
8. **Spawn grids** on several maps were moved so all 24 spawn spots are on the start plaza (Spin City too). Check nobody spawns over the edge.
