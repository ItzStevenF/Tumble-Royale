# Roadmap and status

Status words: **Not started**, **Written** (code exists, passes lint/format/unit tests/place build, NOT tested in Studio), **Studio-tested** (checklist in `06-testing.md` passed), **Done** (tested and polished).

Latest phase written: **Phase 10** (all ten phases written)

| Phase | Scope | Status |
|------|-------|--------|
| 1 | Architecture, movement, camera, test arena | Written, not Studio-tested |
| 2 | Lobby, round management, qualification | Written, not Studio-tested |
| 3 | First playable course (Spin City) | Written, not Studio-tested |
| 4 | Last Tile, Slime Escape, Door Disaster, Jump Frenzy, map rotation | Written, not Studio-tested |
| 5 | Spectator mode, elimination, championship | Written, not Studio-tested |
| 6 | Menus and UI | Written, not Studio-tested |
| 7 | Customization and persistent progression | Written, not Studio-tested |
| 8 | AI contestants, advanced matchmaking | Written, not Studio-tested |
| 9 | More maps, modes, cosmetics | Written, not Studio-tested |
| 10 | Optimization, security, release prep | Written, not Studio-tested |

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

## Phase 4 contents
- Survival mode (`GameModes/Survival.luau`): falling knocks you out; last N standing qualify; time up = everyone standing qualifies; playable solo for Studio tests. Unit tested.
- Race maps can set `fallEliminates = true` (falls knock you out instead of respawning).
- Maps can add their own behaviour with a `start(loaded, ctx)` hook (rising slime, speeding-up beams).
- New tags `Crumble` (tiles that drop after you step on them) and `BreakableDoor` (doors that burst open), run by `Services/BreakablesService.luau`. Nothing breaks in the arena before GO.
- Four maps: Last Tile (survival, two floors of crumbling tiles), Slime Escape (race up and away from rising slime), Door Disaster (race through walls of real and fake doors, shuffled every load), Jump Frenzy (survival, jump one beam and dive under the other while both speed up).
- Rotation now prefers a different mode than the previous round (unit tested).
- A final must end with one winner: if several survive a final, they replay it (up to `Config.Match.MaxExtraFinals` times).
- HUD counter can show custom text ("ALIVE 7 / 3"); feed announces replayed finals.

## Phase 5 contents
- Spectating (`Controllers/SpectateController.luau`, `Services/SpectateService.luau`): knocked-out players watch someone still in the round after 3 s; lobby players get a WATCH MATCH button. Switch with the arrow buttons, Q/E or L1/R1; STOP or B returns to your own camera. The server streams the arena around whoever you watch (`ReplicationFocus`).
- Placement: every contestant gets `MatchPlace` / `MatchSize`. Knocked out mid-round = place in the order you dropped; knocked out at round end = shared place behind everyone who qualified; champion = 1st. ELIMINATED screen says "You placed 7th of 12"; the feed adds the place.
- "Poof" burst when someone is knocked out (`CelebrationService.poof`).
- Championship: the winner gets a gold crown on their head (stays through respawns until the next match starts), `Crowns` count goes up (saved for real in Phase 7), confetti over the podium, and everyone's camera turns to the champion for the victory moment.
- `Ui/Theme.luau`: shared fonts, colours, panels and squishy buttons for all new UI.

## Phase 6 contents
- Loading screen (`src/first/LoadingScreen.client.luau`, in ReplicatedFirst): logo, hopping jelly blobs, rotating tips; fades out when the game and your character are loaded.
- Main menu (`Controllers/MenuController.luau`): PLAY, CUSTOMIZE, SHOP, CHALLENGES, LEADERBOARDS, SETTINGS, HOW TO PLAY. Opens on join, with the MENU button or M; gamepad B goes back. Customize / Shop / Challenges / Leaderboards show "coming soon" until Phase 7 plugs real panels in with `MenuController.setPanel`.
- Match queue: PLAY sets your `Ready` flag through the `SetReady` remote (`Services/ReadyService.luau`, validated and rate-limited). Only ready players are picked for a match, and you stay in the queue between matches until you leave it. `Config.Match.RequireReady = false` turns this off.
- Settings (`src/client/Settings.luau`): camera shake, speed zoom effects, screen text size (Small / Normal / Large), control hints. The camera and HUDs follow them straight away. Saved in Phase 7.
- How to Play: four pages (goal, controls, round types, tips).
- Match results card (`Controllers/ResultsController.luau`) back in the lobby: your place, rounds survived, crowns this session; KEEP PLAYING / TAKE A BREAK.
- Screen scaling (`Theme.attachScale`): menus and HUD panels shrink on phones and grow on big screens, times the text size setting.
- Map preview: the existing round intro card (map name + objective) is the preview; it shows before every round.

## Phase 7 contents
- Saved player data (`Services/DataService.luau`): one DataStore record per player, loaded with a session lock (so two servers can't overwrite each other), retries, autosave every 2 minutes, save on leave and on shutdown. If loading fails (or Studio has no API access) you play with fresh, unsaved data and the HUD says "Progress not saved this session". Old or broken records are cleaned by `Shared/PlayerData.luau` (unit-tested).
- Levels, XP and coins (`Shared/Progression.luau`, `Services/ProgressionService.luau`): rewards for playing, each round you qualify, reaching the final, your placement, and winning. Level curve 100 XP + 25 per level, max 100. The results card shows "+XP +coins" and LEVEL UP. Leaderstats show Crowns and Level.
- Cosmetics (`Shared/Cosmetics.luau`): 36 original items in five categories: body colour, accent colour (hands and feet), hats (all built from parts: party hat, beanie, sprout, road cone, antenna, chef hat, propeller cap, halo, top hat), trails, victory bursts. Free starter items, coin prices and level locks.
- Shop and Customize panels (`Ui/ItemGrid.luau`, `Ui/Panels/`): buy with coins, equip what you own. All buying and equipping is checked on the server (`Services/InventoryService.luau`, rate-limited).
- Look (`Services/AppearanceService.luau`): with `Config.Appearance.UniformLook = true` everyone becomes a plain jelly-bean in their chosen colours (avatar clothes and accessories removed), plus hat and trail. Re-applied on respawn and when you equip something. Your victory burst plays when you qualify.
- Challenges (`Shared/Challenges.luau`): 3 daily and 2 weekly picked the same way on every server from the date; progress from matches, CLAIM for coins and XP. Unit-tested.
- Leaderboards (`Services/LeaderboardService.luau`): all-time crowns (OrderedDataStore, top 10) and this server's players.
- Settings are now saved with your profile.
- Profile badge (`Controllers/ProfileHud.luau`): level, XP bar, coins and crowns in the lobby.

## Phase 8 contents
- AI contestants ("bots"). When the lobby countdown ends, empty spots are filled with bots up to `Config.Bots.FillTo` (16) contestants. With bots on, one player who presses PLAY is enough to start a match on a public server (`Config.Bots.MinHumans`).
- Each bot has its own skill (bell curve around `Config.Bots.AverageSkill`), which sets reaction time, a slightly lower top speed, how often it misses a jump or reacts late, which lane it likes and how bold it is. Original two-part names ("Wobblebean", "Pudding Pop" style). Every bot gets its own body colour and most wear shop cosmetics. Pure logic in `Shared/BotLogic.luau` (unit-tested).
- Bots play fair: they steer with `Humanoid:Move` and jump with `Humanoid.Jump` like a player, see the course with raycasts, never teleport except the checkpoint respawn a player gets, and never read which doors are real. Server-side they get knocked over by sweepers and bumpers and launched by bounce pads with the same numbers as players.
- Every map has bot directions: race maps a `botRoute` (points toward the finish, with branches for Spin City's lanes and hammer row and Slime Escape's Backslide or side stairs, and door walls for Door Disaster); survival maps a `botArea`. Maps without them still work (bots head for the finish, or wander around the spawns).
- Bots are full contestants: they qualify, get eliminated, show in the feed, can win the crown, and can be spectated. They earn and save nothing and are removed after each match.
- Matchmaking (`Services/MatchmakingService.luau`): public or private server, minimum players, how many bots. On a private server one player can start, and the owner picks OFF / 8 / 12 / 16 / 24 contestants in the new FRIENDS panel. Everyone can press INVITE FRIENDS (Roblox's own invite prompt).

## Phase 9 contents
- **Team mode** (`GameModes/Team.luau`, maths in `Shared/TeamLogic.luau`, unit-tested): contestants are split into 2 to 4 teams (CORAL, SKY, LIME, SUNNY) sized so the losing team is about the number the round plan wants out. Run over `PaintTile` floor tiles to paint them; stepping on another team's tile steals it. At time up the team with the fewest tiles is knocked out. Falls respawn you. A team-coloured glow and a HUD hint ("You're on team SKY!") show your team; the counter shows every team's score.
- **Color Clash** (team map): 144 tiles on a square floor, a low centre sweeper and four bumpers. Never a final, needs 4+ contestants.
- **Food Avalanche** (race): run up a 180-stud hill while giant melons, oranges, meatballs, tomatoes and cheese wheels roll down at you, faster as the round goes on. Crates to shelter behind, one checkpoint.
- **Tilt Trouble** (race): every platform rocks. Side-to-side planks, two lanes of nose-to-tail planks, then a 3 x 3 wobble grid; two checkpoints.
- New surface tag **`Tilter`**: a platform rocking about its centre (Swinger and Tilter share one servo setup in `SurfaceService`). New tag **`PaintTile`** for Team mode floors.
- **Cosmetic collections**: items can belong to a themed set (`collection` in `Shared/Cosmetics.luau`). Two new sets, 12 items: *Snack Pack* (Berry Smoothie, Mustard, Cupcake Cap, Snack Stack, Sprinkles trail, Popcorn Pop) and *Team Spirit* (Coral, Sky Stripe, Sun Visor, Pennant Cap, Team Colours trail, Fireworks). Shop and Customize tiles show the set name. 48 items in all. Catalogue rules unit-tested.
- Bots play all three new maps (`botRoute` / `botArea`).

## Phase 10 contents
- **Movement check** (`Shared/MovementCheck.luau`, unit-tested, run by `Services/MovementValidator.luau` 4 times a second): flags a character that jumps far in one sample (teleport) or holds an impossible speed for a second (speeding). Only sideways distance counts, so falls and bounce pads never trigger it. A lag freeze followed by catch-up is forgiven. When the server moves someone on purpose (respawn, round start) it says where to, and for 1.5 s the character may be at its old spot or near that target, but nowhere else.
- **Enforcement**: a flagged player is put back where they last were honestly. Race finishes don't count for 3 s after a strike, so teleporting to the finish arch doesn't qualify you. Kicking is built but off (`KickStrikes = 0`).
- **Rate limiting** (`Shared/RateLimiter.luau`, unit-tested): the leaderboard request is now limited too. All other remotes already had checks (audited).
- **Performance watch** (`Services/PerfService.luau`): server FPS and moving-part count every 2 s, a warning naming the map after 3 slow samples. The F3 overlay shows both.
- **Release prep**: version label on the main menu (`Config.Release.Version`), F3 overlay Studio-only in live games, and `docs/09-release-checklist.md` (what to check, configure and publish, with Steven's own steps marked).

## Upcoming
All ten phases are written. Next: Studio-test every phase checklist in `06-testing.md`, then follow `09-release-checklist.md`. Meanwhile new maps and modes are added one per commit (listed below as they land).

## Extra maps and modes (after Phase 10)
Each is written and build-checked, not Studio-tested, with its own checklist in `06-testing.md`.
- **False Footing** (race): two fields of identical round stepping pads over the slime. Some hold and keep a glowing footprint; the rest wobble and drop away for good. One safe path always exists (`Shared/FootingLayout.luau`, unit-tested). Which pads hold lives only in a server-side table, so nothing on a client gives it away. Bots pick pads from what they can see (dropped pads, footprints) with `BotLogic.choosePad`.
- **Wall Panic** (race): a hall with 8 rows of 5 wall blocks that rise out of the floor and sink back in a rolling wave (MovingPlatform on Y, so you can ride one up). Faster after the checkpoint. Bots find gaps with their normal sidestep and stuck reflexes.
- **Crown mode and Crown Rush**: a new mode (`GameModes/Crown.luau`, maths in `Shared/CrownLogic.luau`, unit-tested). A gold circle with a floating crown hops between spots; standing in it fills your crown time, and the first to the goal qualify. A crowded circle fills at half speed. Crown Rush is its first map: a round island with three terraces, a centre sweeper and bumpers. Bots follow the circle after noticing it move. Also: `Build.part` now sets `Shape` before other properties.
- **Ice Breaker** (survival, can be a final): a frozen pond of slippery ice slabs around a snow island with a slow sweeper. Every few seconds (7 s easing to 3 s) a straight crack crosses the pond; slabs on it turn white, shake, then sink. A crack never takes more than a fifth of what's left (`Shared/IceLogic.luau`, unit-tested). Bots now move away from ground marked `Cracked` or gone (all survival maps).
- **Factory Frenzy** (race): three backward belts with crates sliding across (Loading Dock), a wide belt pushing you toward an open edge under three slamming presses (Press Line), then two robot arms turning opposite ways (Sorting Bay). Two checkpoints. Built only from existing tags (`Conveyor`, `MovingPlatform`, `Knockback`, sweepers).
- **Wind Tunnel** (race): a rail-less bridge with three crosswind stretches where fans on each side take turns (Breezeway), stepping stones under a headwind that gusts (Headwind Steps), then a round floor where the wind slowly turns full circle (Turnabout). Fan lights show grey, amber (about to blow) and blue (blowing); a floating arrow shows the Turnabout wind. Gust timing is in `WindLogic` (unit-tested). Bots now feel wind exactly like players (`BotBody.windDrift`) and patient ones wait out a headwind at a gap (`BotLogic.waitsAtGap`).
- **Pirate Panic** (race): hop across four little ships sailing side to side (Ship Hop), cross a big rolling deck while three cannons fire cannonballs across it (Cannon Deck; a cannon's mouth glows before it fires), then balance along three rocking planks with a swinging anchor over the middle one (Plank Run). Bots now wait at a gap until they can see something to land on (`BotLogic.waitsAtGap`), so they time ship jumps instead of leaping into the sea.
- **Space Scramble** (race): a new `LowGravity` tag (zone box, `Gravity` fraction) makes jumps go higher and farther for players (client `SurfaceEffects`) and bots (`BotBody`) alike. The map: floating rocks with long gaps and one drifting rock (Moon Hops), a round deck with two sweeper arms (Orbit Deck), then star tiles that drop away and come back (Star Steps). Bots look farther ahead for a landing in low gravity.
- **Candy Catastrophe** (race): a new `Sticky` tag (`SpeedFactor`) slows running for players (`MovementController.setSpeedScale`, set by `SurfaceEffects`) and bots alike. The map: a syrup swamp with gumdrop bounce pads and two candy-cane sweepers (Syrup Swamp), three spinning lollipop discs over a chocolate river (Lollipop Lane), then sliding gummy blocks with a caramel strip in the middle (Gummy Gauntlet).
- **Volcano Run** (race, falls knock you out): a lava flow pours along the course behind you and speeds up (`VolcanoLogic.front`, unit-tested); anyone it catches is out. Ahead: vents that glow then erupt in fire columns that throw you up (Ash Fields), a rail-less bridge where red circles mark falling rocks (Rock Fall), and crust tiles that drop for good once stepped on (Crust). Different from Slime Escape, which rises upward instead of chasing you along the ground.
- **Jungle Jump** (race): hop across six logs that roll in alternate directions over a river (Log Roll), cross a temple hall of trap tiles that glow orange and then shoot up spikes in a checkerboard pattern (Spike Hall), and duck past three swinging stone idols on a narrow bridge (Idol Bridge). Spike stabs send you back to your checkpoint. Bots treat a glowing tile like a gap, the same warning a player sees.
- **Toybox Trouble** (race): you're tiny in a giant bedroom and the carpet below is the danger. Hop across giant toy blocks that step up and down, with a pair of toy-train wagons sliding side to side in the middle (Block Climb); cross a rug where wind-up toy cars drive back and forth in four lanes, with spinning-top posts to hide behind (Car Crossing); then bounce over a mattress that never stops bouncing you, past pillows and a ceiling mobile's sweeping arm (Bed Bounce). Uses existing tags only.
- **Championship Mountain** (race, finals only): one long climb that mixes the skills from earlier rounds. Icy steps that rise 2 studs each (Glacier Steps), a narrow rail-less ridge with crosswinds that switch sides and two swinging hammers, with lamps that turn amber before the wind blows (Gale Ridge), stone pistons bobbing up and down as a staircase (Piston Stairs), crumbling snow tiles, then a big turning disc with a sweeper above it and a last ramp to the summit and its cup. First to the top wins. All brief maps (6–20) are now built.
- **Hot Bomb** (new mode) and **Bomb Bowl** (its arena): some players start with a ticking bomb over their head; touch someone to pass it on; whoever holds one when time runs out is knocked out. Rules in `BombLogic` (unit-tested). Bots chase while holding and run from holders while not, using only what a player can see. Rounds only, 4+ players.
- **Collection** (new mode, from the brief) and **Star Catcher** (its arena): stars pop up around five floating islands joined by bridges; grab 8 to qualify, or have the most when time runs out. Two islands have high ledges reached by bounce pads. Rules in `CollectLogic` (unit-tested). Bots go for stars they can walk to and use the bridges (`botVia`).
- **Splash Square** (second Team map): a round town square of paving stones to paint, with four street rollers trundling across it in lanes and a fountain bumper in the middle. Never a final, needs 4+ contestants.
- **Crown Carousel** (second Crown map): a fairground in the clouds where the gold circle hops between a turning carousel, four raised stands and four short sweeper bars you keep jumping while you hold it. The crown circle builder moved to `Util/CrownZone.luau` so both Crown maps share it.
- **Frosty Fuse** (second Hot Bomb map): a square ice rink with a clockwise loop of conveyor belts round the middle, a snowman bumper and corner bumpers. Slippery turns make dodging harder; the belts are a fast escape.
- **Comet Hill** (second Collection map): a round hill of three 2-stud steps, all joined (no bridges). The base ring is calm, the middle ring has three short sweepers and the summit a long one, so the highest stars are close but hard to grab. Goal 7 stars.
- **Spotlight Stage** (survival, can be the final): a round stage of tile rings. Every few seconds the lights go out over a wedge and its tiles glow red, then drop; at 40 s and 75 s the outer ring left folds away. Rules in `StageLogic` (unit-tested). Bots now also step off their own floor once they notice it is about to go (red `Danger` tiles here, cracked ice in Ice Breaker).
- **Team mode "collect" objective** and **Firefly Field**: Team maps can set `teamObjective = "collect"`; glowing pick-ups appear around the map and each one a member grabs scores for the team (lowest team out). The star spawning and grabbing moved into `Util/StarField.luau`, shared by Collection mode and Team mode. Firefly Field is a round dusk meadow with three windmill sweepers and haystack bumpers.
- **Raft Riot** (survival, can be the final): seven rocking rafts (`Tilter`) on a lake with a wind that switches between east-west and north-south gusts. Shore lanterns glow amber on the side the next gust comes from, then blue while it blows.
- **Shade Shift** (survival, can be the final): an 8 x 8 floor of coloured tiles and a big board that calls a colour (by colour and by name) and counts down; every other colour drops for a moment. Calls speed up from 5 s to 2.5 s and the colours in play go from 3 to 6. Rules in `ShadeLogic` (unit-tested).
- **Bubble Bath Bash** (race): a giant bathtub. A slippery soap ramp with rubber-duck bumpers, bouncy sponges over the water, a low-gravity bubble column with bobbing bubble pads, then a spinning plug with a soap-bar sweeper before the finish on the tub rim.
- **Pad Grab mode** and **Party Plaza**: a new mode. Everyone roams, then some pads light up, fewer than players; stand on one to claim it (it turns gold) and anyone without a pad when time runs out is out. Repeats until only the target is left, so it works as a final too. Rules in `PadLogic` (unit-tested); bots run for a free lit pad after their reaction time. Party Plaza is a round dance plaza with 24 pads and a slow bar sweeping round it.
- **Pinball Palace** (second Pad Grab map): a walled square table (nobody falls off) with 24 pads in a grid, round bumpers between them, four spinning flipper bars and a launcher bumper in the middle.
- **Rooftop Rush** (race): roof hops over the street, a crane alley with swinging wrecking balls, window-cleaner cradles sliding side to side, air vents (bounce pads) that launch you up a wall to a taller roof, then a glass skybridge that cracks under you before the helipad finish.
- **Clockwork Crown** (third Crown map): a giant clock face in the sky. The short hour hand is low and slow (jump it), the long minute hand is high and faster, turning the other way (dive under it). The gold circle hops between four spots near the rim and four nearer the middle.
- **Seesaw Showdown** (third Hot Bomb map): the whole arena is one giant see-saw that rocks front to back, so uphill is slow and downhill is fast. Rails with gaps on the rising edges, four barrel bumpers welded to the board.
- **Pearl Reef** (third Collection map): an underwater reef with low gravity everywhere. Low coral shelves are an easy hop; the tall coral towers need a jellyfish bounce. An eel sweeps the middle and a current pushes you sideways.
- **Temple Tiles** (third Team map): paint a four-tier stepped temple. Stone sleds slide along the bottom ring, so you hop up a step to let them pass; a sun bar spins on the small top tier.
- **Freeze Tag** (new mode) and **Snowdrift Yard** (its map): a few Frosters freeze runners on touch; a frozen runner thaws when another runner stands next to them for 2 s. Frosters win if everyone is frozen, otherwise the free runners do. Rules in `FreezeLogic` (unit-tested); bots chase, flee and thaw using only roles a player can see. Rounds only, 3+ players. The yard is walled, with pine trees and an igloo to run round, low snowbanks and slippery ice patches.
- **Hedge Hollow** (second Freeze Tag map): a walled garden of tall hedges you can't see or jump over, a fountain in the middle, and four corner sprinklers that throw you over a hedge. The spawn ring is kept clear as an open running track.
- **Midnight Museum** (race): run down a museum hall while the Night Watchman looks away; when its eye turns red, anyone still moving is sent back to their last checkpoint. Plinths to weave round, a zigzag gallery, then narrow planks over a pit where stopping is the hard part. Rules in `StatueLogic` (unit-tested); bots obey the eye after their reaction time and sometimes get caught.
- **Lily Lagoon** (third Pad Grab map): a pond of lily pads with one grab pad on each, so claiming a pad means hopping across open water. A reed turns on the big middle lily pad. New map field `botHopGaps` lets bots jump gaps in a survival-style arena.
- **Meteor Meadow** (survival): a floating meadow of 81 tiles under a meteor shower. Tiles glow as a meteor's shadow grows, then the meteor lands and the tile is gone. Waves get faster and bigger; 12 tiles are always left. Rules in `MeteorLogic` (unit-tested).
- **Lighthouse Isle** (fourth Crown map): a round island with a lighthouse in the middle. A low wave rolls across the island and back all the time; jump it or stand on one of three flat rocks, just higher than the wave. The gold circle hops between the rocks and the beach.
- **Honey Hive** (fourth Collection map): inside a beehive. Three staircases of wax cells climb toward the wall (the top drops are the quietest), three sticky honey puddles slow you down, and a bee turns on the queen's cell in the middle.
- **Boombox Ballroom** (fourth Hot Bomb map): a round dance hall with a big spinning turntable in the middle, four bass pads that bounce you away from a bomb holder, and four speaker stacks that knock you back.
- **Skate Splat** (fifth Team map): paint a skate park, ramps and all. Two funboxes with wedge ramps at each end (the ramps are paint tiles too), a skateboard rolling down the middle lane, and two grind rails to hop.
- **Weathervane Hill** (survival, can be the final): a fenceless hilltop where gusts blow from a new compass direction each time, a little stronger each time. The weathervane warns you; stone walls and boulders give shelter.
- **Sandcastle Siege** (sixth Crown map): a giant sandcastle on a beach. The gold circle hops between the keep, the towers and the sand; a slow moat rings the castle and crabs scuttle along the beach.
- **Sushi Spin** (sixth Collection map): a giant sushi bar. A conveyor ring carries you round the chef's counter; sushi appears on the belt, the tables, the floor and on the counter under the chef's knife.
- **Grand Clock** (fifth Pad Grab map, can be the final): the face of a giant clock. Pads sit on the hour marks and an inner ring; a fast, low minute hand (jump it) and a slow, high hour hand (get out of its way) sweep the middle.
- **Bouncy Castle** (fourth Freeze Tag map): inside a giant inflatable castle. Eight spring pads pop you up as you run over them, the inflatable walls bounce you back into play, and a soft hump sits in the middle.
- **Bakery Bustle** (race): a giant bakery. A dough belt runs backward under sliding rolling pins, cake tiers climb under a turning baker's paddle, an oven wall has three doorways, a cooling slide speeds you down, and donut bumpers guard the finish.
- **Crystal Quarry** (sixth Team map, collect objective): teams grab crystals in a mine quarry. Raised ledges along both long walls hold half the crystals and are reached by steps; down on the floor two mine carts trundle along their rails and knock people over.
- **Pendulum Pier** (survival, can be the final): five big hammers swing along a wooden pier over the sea. The outer planks drop away in pairs every 18 seconds, after a red warning, so the pier narrows from 40 wide to 16 and pushes everyone toward the hammers.
- **Sky Garden** (fifth Hot Bomb map): floating islands with no wall. Six islands round a centre island (with a turning rake), joined by short jumps and stepping stones, so every escape is a leap. A fall puts you back on a spawn island, bomb and all.
- **Orchard Rush** (fifth Collection map): pick up apples in an orchard. They drop beside the trees, on a stepped haystack in the middle and in the corners, and two runaway barrels roll along the edges, so the quick way between corners runs down a barrel lane.
- **Pillow Fort** (fifth Crown map): a giant bedroom. The gold circle hops between the bed (with a bouncy mattress), the couch cushions, inside a pillow fort, the rug (with a pillow swinging round) and two floor corners where a toy car drives past.
- **Dodgem Derby** (fourth Pad Grab map): a fairground dodgem floor. The pads sit in a grid and five bumper cars zoom up and down the lanes between the rows, so you time your dash across a lane to reach a lit pad.
- **Mushroom Grove** (third Freeze Tag map): a round forest clearing with a hollow log to duck through, three stepped mushrooms to climb out of reach, giant mushrooms to hide behind, sticky mud and two puffball bounce pads.
- **Treadmill Tumble** (survival): the floor is one huge treadmill rolling toward an open edge, and it speeds up through the round. Blocks slide across and knock you back; four rest islands crumble a moment after you step on them.
