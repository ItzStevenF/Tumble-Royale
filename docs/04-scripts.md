# Script reference

One line per file. Each file also starts with a header comment explaining it in more detail.

## Shared (`src/shared` -> ReplicatedStorage.Shared)
| File | Purpose |
|------|---------|
| `Config.luau` | Every tuning number (world, movement, surfaces, camera, validation). |
| `Tags.luau` | CollectionService tag names + which attributes each reads. |
| `Remotes.luau` | Declares/creates RemoteEvents. `Remotes.init()` (server), `Remotes.get(name)`. |
| `MovementStateMachine.luau` | Pure movement state logic (dive, slide, stumble, recover, stagger). Unit-tested. |
| `MathUtil.luau` | Pure math helpers (smoothing, flat vectors, stun time). Unit-tested. |
| `Spring.luau` | Critically damped spring (camera FOV). Unit-tested. |
| `Signal.luau` | Tiny in-process event object. |
| `MatchRules.luau` | Round plan (24>16>10>5>1, scaled to any count) and qualify targets. Unit-tested. |
| `MapRotation.luau` | Picks the next map (fits players, final vs normal round, avoids repeats, weights). Unit-tested. |
| `Cosmetics.luau` | Every cosmetic item (colours, hats, trails, victory bursts), prices, levels, collections, `canBuy`. Rules unit-tested. |
| `Progression.luau` | Level curve and match rewards. Unit-tested. |
| `Challenges.luau` | Daily and weekly challenge pools, picking, progress, claiming. Unit-tested. |
| `SettingsSchema.luau` | Player settings definitions shared by client and server. |
| `PlayerData.luau` | Saved record shape and `reconcile` for old or broken saves. Unit-tested. |
| `MatchState.luau` | Names of match phases, player statuses and replicated attributes. |
| `BotLogic.luau` | Pure bot maths: names, skill, reaction delay, mistakes, route planning, door choice, wander points. Unit-tested. |
| `MovementCheck.luau` | Pure movement-cheat check: teleport and sustained-speed verdicts, grace for server moves, strikes that fade. Unit-tested. |
| `RateLimiter.luau` | Token-bucket limiter per player for remotes. Unit-tested. |
| `IceLogic.luau` | Ice Breaker crack waves: line distance, which slabs a crack hits, crack size cap, wave timing. Unit-tested. |
| `VolcanoLogic.luau` | Volcano Run timing: how far the lava flow has come, and each vent's idle / warn / erupt state. Unit-tested. |
| `WindLogic.luau` | Wind map timing: crosswinds that switch sides, headwind gusts, a wind that turns in a circle. Unit-tested. |
| `shared/GustLogic.luau` | Gust timing for Weathervane Hill: calm, warn, blow and strength by time, and a compass direction per gust that never repeats back to back. Tested in Lune. |
| `BombLogic.luau` | Hot Bomb rules: how many bombs, pass timing, closest player in range, fuse blink speed, and bot chase / flee choices. Unit-tested. |
| `ShadeLogic.luau` | Shade Shift rules: colours in play, dealing tile colours, picking the call, timings. Unit-tested. |
| `StageLogic.luau` | Spotlight Stage rules: tile rings, blackout wedges, curtain calls, timings. Unit-tested. |
| `FreezeLogic.luau` | Freeze Tag rules: how many Frosters, thaw progress, who wins, HUD texts. Unit-tested. |
| `StatueLogic.luau` | Watcher-light rules (Midnight Museum): the green/amber/red cycle, who is caught, bot reaction. Unit-tested. |
| `MeteorLogic.luau` | Meteor Meadow rules: wave timing and size, which tiles, how the meteor falls. Unit-tested. |
| `PadLogic.luau` | Pad Grab rules: how many pads light up, who holds which pad, who is out, HUD texts. Unit-tested. |
| `CollectLogic.luau` | Collection rules: free spots, reach test, time-up ranking, which star a bot goes for, HUD texts. Unit-tested. |
| `CrownLogic.luau` | Crown mode maths: in-zone test, crowd rate, next spot, time-up ranking, texts. Unit-tested. |
| `FootingLayout.luau` | Which False Footing pads hold: always one safe path across. Unit-tested. |
| `TeamLogic.luau` | Team mode maths: team count, dealing players into teams, ranking, the losing team, counter text. Unit-tested. |
| `BotDirectory.luau` | Reads bots from `ReplicatedStorage.Bots` (client and server): `everyone()`, `isPresent()`. |

## Server (`src/server` -> ServerScriptService.Server)
| File | Purpose |
|------|---------|
| `init.server.luau` | Boots services in order. |
| `Services/WorldService.luau` | Gravity, respawn time, collision groups. |
| `Services/CharacterService.luau` | Character setup on spawn, disables unused Humanoid states, fall-off-map check. |
| `Services/SurfaceService.luau` | Slippery, Conveyor, Spinner, MovingPlatform, Swinger, Tilter, Hazard tags. |
| `Services/MovementValidator.luau` | Runs `MovementCheck` on every player 4 times a second; pulls cheaters back, blocks race finishes after a strike, optional kick. `expectMove` before server moves. |
| `Services/TestArenaBuilder.luau` | Builds the Phase 1 movement test arena at runtime (reached from the lobby practice pad). |
| `Services/RespawnService.luau` | Checkpoints, fall handling, teleporter pads, `teleport()` used by everything. |
| `Services/LobbyBuilder.luau` | Builds the lobby (spawn, podium, bounce pads, practice pad). |
| `Services/MatchService.luau` | The match loop: lobby, rounds, qualification, champion. |
| `Match/MapLoader.luau` | Loads one map into `workspace.Arena` (code-built or from `ServerStorage.Maps`). |
| `Match/MapRegistry.luau` | Collects every map definition in `Maps/`. |
| `GameModes/init.luau` | Mode registry + the mode interface (documented in the header). |
| `GameModes/Race.luau` | Race: first N to a `Finish` volume qualify. |
| `Maps/WarmUpDash.luau` | Short starter race map. |
| `Maps/SpinCity.luau` | Spin City: the first full race course (Phase 3). |
| `Maps/LastTile.luau` | Last Tile: survival on two floors of crumbling tiles. |
| `Maps/SlimeEscape.luau` | Slime Escape: race up away from rising slime; falls knock you out. |
| `Maps/DoorDisaster.luau` | Door Disaster: race through walls of real and fake doors. |
| `Maps/JumpFrenzy.luau` | Jump Frenzy: survival on a round stage with two speeding beams. |
| `GameModes/Crown.luau` | Crown: stand in the moving gold circle to fill crown time; first to the goal qualify, the rest by most time. |
| `GameModes/Bomb.luau` | Hot Bomb: pass the ticking bomb by touching someone; holders when time runs out are knocked out. |
| `Maps/BombBowl.luau` | Bomb Bowl: walled round arena for Hot Bomb with crates, bumpers, a turning dais and escape pads. |
| `GameModes/Freeze.luau` | Freeze Tag: Frosters freeze Runners on touch; Runners thaw each other by standing close; Frosters win if all are frozen. |
| `GameModes/Pads.luau` | Pad Grab: pads light up, fewer than players; anyone without a pad when time runs out is knocked out. |
| `Maps/PartyPlaza.luau` | Party Plaza: Pad Grab on a round dance plaza with 24 pads and a slow sweeping bar. |
| `Maps/PinballPalace.luau` | Pinball Palace: Pad Grab on a walled pinball table with bumpers and flipper bars. |
| `GameModes/Collect.luau` | Collection: grab glowing stars around the arena; first to the goal qualify, the rest by most stars. |
| `Maps/StarCatcher.luau` | Star Catcher: Collection on floating islands joined by bridges, with high ledges and a sweeper. |
| `GameModes/Team.luau` | Team: paint `PaintTile` floors; the team with the fewest tiles is knocked out (Phase 9). |
| `Maps/ColorClash.luau` | Color Clash: Team mode floor of 144 tiles (Phase 9). |
| `Maps/ClockworkCrown.luau` | Clockwork Crown: Crown mode on a clock face whose hour and minute hands sweep round. |
| `Maps/SeesawShowdown.luau` | Seesaw Showdown: Hot Bomb on one big board tagged Tilter, with rails and barrels welded on. |
| `Maps/PearlReef.luau` | Pearl Reef: Collection mode underwater, with low gravity, jellyfish bounce pads, an eel sweeper and a current. |
| `Maps/TempleTiles.luau` | Temple Tiles: Team paint on a stepped temple, with sliding sleds and a sun bar on top. |
| `Maps/TreadmillTumble.luau` | Treadmill Tumble: Survival on one big conveyor that speeds up (start()), with sliding blocks and crumbling rest islands. |
| `Maps/WeathervaneHill.luau` | Weathervane Hill: Survival on a windy hilltop; one WindZone driven by `GustLogic`, a turning weathervane and lamp, stone walls and boulders as shelter. |
| `Maps/SandcastleSiege.luau` | Sandcastle Siege: Crown on a sandcastle; keep and towers to climb, a Sticky moat, four knockback crabs, 6 circle spots. |
| `Maps/SushiSpin.luau` | Sushi Spin: Collection round a sushi bar; a ring of 16 conveyor segments, a knife sweeper on the counter, 20 sushi spots. |
| `Maps/GrandClock.luau` | Grand Clock: Pad Grab on a clock face; 24 pads on two rings, two stacked sweepers as the clock hands. |
| `Maps/BouncyCastle.luau` | Bouncy Castle: Freeze Tag in an inflatable castle; eight spring pads, Knockback walls, corner towers and a centre hump. |
| `Maps/BakeryBustle.luau` | Bakery Bustle: Race with a backward conveyor and rolling pins, cake-tier stairs under a sweeper, an oven wall with doorways, a downhill conveyor and donut bumpers. |
| `Maps/CrystalQuarry.luau` | Crystal Quarry: Team (collect objective) in a quarry with raised ledges and steps, two no-collide mine carts and crystal bumpers. |
| `Maps/PendulumPier.luau` | Pendulum Pier: Survival on a pier with five pendulum hammers; start() drops the outer plank columns in pairs at 20, 38 and 56 s. |
| `Maps/SkyGarden.luau` | Sky Garden: Hot Bomb on floating islands joined by short jumps and stepping stones (`botHopGaps`); no wall, falls respawn. |
| `Maps/OrchardRush.luau` | Orchard Rush: Collection in an orchard; apples by the trees, on a stepped haystack and in the corners; two no-collide barrels roll the edge lanes. |
| `Maps/PillowFort.luau` | Pillow Fort: Crown in a giant bedroom; spots on the bed, couch, inside a pillow fort, the rug and the floor; pillow sweeper and toy car. |
| `Maps/DodgemDerby.luau` | Dodgem Derby: Pad Grab on a dodgem floor; a grid of pads with bumper cars (no-collide knockback) running the lanes. |
| `Maps/MushroomGrove.luau` | Mushroom Grove: Freeze Tag in a forest clearing with a hollow log, stepped and giant mushrooms, mud and puffball bounce pads. |
| `Maps/SkateSplat.luau` | Skate Splat: Team paint in a skate park; funbox tops and wedge ramps are paint tiles too. |
| `Maps/BoomboxBallroom.luau` | Boombox Ballroom: Hot Bomb on a dance floor with a turntable, bass bounce pads and speaker bumpers. |
| `Maps/HoneyHive.luau` | Honey Hive: Collection in a beehive with wax-cell stairs, sticky honey puddles and a bee sweeper. |
| `Maps/LighthouseIsle.luau` | Lighthouse Isle: Crown on an island with a sweeping wave and three rocks just above it. |
| `Maps/MeteorMeadow.luau` | Meteor Meadow: Survival on a tile meadow; start() drops meteors on glowing tiles. |
| `Maps/LilyLagoon.luau` | Lily Lagoon: Pad Grab on lily pads over water (every move is a jump). |
| `Maps/MidnightMuseum.luau` | Midnight Museum: race that freezes when the Watchman's eye is red (start() runs the light and sends movers back). |
| `Maps/HedgeHollow.luau` | Hedge Hollow: Freeze Tag in a hedge garden (tall hedges, fountain, corner sprinklers that bounce you over). |
| `Maps/SnowdriftYard.luau` | Snowdrift Yard: Freeze Tag in a walled snowy yard with pines, an igloo, snowbanks and ice patches. |
| `Maps/RooftopRush.luau` | Rooftop Rush: race over city roofs (wrecking balls, cradles, air vents, glass skybridge). |
| `Maps/BubbleBathBash.luau` | Bubble Bath Bash: race across a bathtub (soap slide, sponges, low-gravity bubbles, spinning plug). |
| `Maps/ShadeShift.luau` | Shade Shift: survival where a board calls a colour and every other colour of tile drops. |
| `Maps/RaftRiot.luau` | Raft Riot: survival on seven rocking rafts with a shifting wind and shore lanterns that warn of gusts. |
| `Maps/FireflyField.luau` | Firefly Field: Team mode with the collect objective on a dusk meadow (fireflies, windmill sweepers, haystacks). |
| `Maps/SpotlightStage.luau` | Spotlight Stage: survival on a round stage whose wedges and outer rings drop away. |
| `Maps/CometHill.luau` | Comet Hill: Collection on a stepped round hill with sweepers on the upper rings. |
| `Maps/FrostyFuse.luau` | Frosty Fuse: Hot Bomb on a slippery ice rink with a loop of conveyor belts. |
| `Maps/CrownCarousel.luau` | Crown Carousel: Crown mode on a cloud fairground with a carousel, four stands and four short sweepers. |
| `Maps/SplashSquare.luau` | Splash Square: Team mode on a round square of paving stones, with street rollers and a fountain bumper. |
| `Maps/FoodAvalanche.luau` | Food Avalanche: race up a hill while giant food rolls down (Phase 9). |
| `Maps/TiltTrouble.luau` | Tilt Trouble: race across rocking platforms (Phase 9). |
| `Maps/WallPanic.luau` | Wall Panic: race down a hall where wall blocks rise and sink in waves. |
| `Maps/FactoryFrenzy.luau` | Factory Frenzy: race against belts, sliding crates, presses and robot arms. |
| `Maps/VolcanoRun.luau` | Volcano Run: outrun a lava flow past fire vents, falling rocks and crumbling crust (falls knock you out). |
| `Maps/ChampionshipMountain.luau` | Championship Mountain (finals only): icy steps, a windy ridge with hammers, bobbing pistons, crumbling tiles and a spinning summit. |
| `Maps/ToyboxTrouble.luau` | Toybox Trouble: giant toy blocks, toy cars and a bouncing bed in a huge bedroom. |
| `Maps/JungleJump.luau` | Jungle Jump: rolling logs over a river, a temple hall of spike traps, and swinging stone idols. |
| `Maps/CandyCatastrophe.luau` | Candy Catastrophe: race through sticky syrup, spinning lollipops and sliding gummy blocks. |
| `Maps/SpaceScramble.luau` | Space Scramble: low-gravity race over floating rocks, an orbit deck with sweepers, and falling star tiles. |
| `Maps/PiratePanic.luau` | Pirate Panic: race across sailing ships, a rolling deck under cannon fire, and rocking planks. |
| `Maps/WindTunnel.luau` | Wind Tunnel: race through switching crosswinds, headwind gusts and a turning wind. |
| `Maps/IceBreaker.luau` | Ice Breaker: survival on slippery ice; crack lines break slabs in waves. |
| `Maps/CrownRush.luau` | Crown Rush: Crown mode on a round island with terraces, sweeper and bumpers. |
| `Maps/FalseFooting.luau` | False Footing: race over stepping pads where some drop away; held pads glow. |
| `GameModes/Survival.luau` | Survival: falls knock you out; last N standing qualify. |
| `Services/BreakablesService.luau` | `Crumble` tiles and `BreakableDoor` doors (server-side detection). |
| `Services/CelebrationService.luau` | Champion crown, confetti, knockout "poof". |
| `Services/ReadyService.luau` | Match queue: the PLAY button's `SetReady` remote and the `Ready` attribute. |
| `Services/DataService.luau` | Loads and saves player data (session lock, retries, autosave, shutdown). |
| `Services/ProgressionService.luau` | Match rewards, levels, stats, challenges, leaderstats, profile pushes. |
| `Services/InventoryService.luau` | `ProfileRequest` remote: buy, equip, claim, save settings (all validated). |
| `Services/AppearanceService.luau` | Dresses characters: colours, part-built hats, trails. |
| `Services/LeaderboardService.luau` | All-time crowns board and this server's board (requests rate-limited). |
| `Services/PerfService.luau` | Server FPS and awake-part count on the MatchState folder; warns when slow. |
| `Services/BotService.luau` | Makes AI bots, gives them a plan each round (race, survive, crown, bomb or collect), runs their brains, removes them after a match. |
| `Services/MatchmakingService.luau` | Public/private server rules, minimum players, how many bots; owner settings remote. |
| `Match/Contestants.luau` | Players plus bots: `all`, `fromPart`, `fromCharacter`, `byUserId`, `isBot`, `isPresent`. |
| `Bots/Bot.luau` | One bot: Player-like object, its folder in `ReplicatedStorage.Bots`, builds its R15 character. |
| `Bots/BotBrain.luau` | A bot's decisions: follow the route, pick doors, wander safe spots, chase or flee in Hot Bomb, go for stars in Collection, jump gaps and obstacles, react late or miss. |
| `Bots/BotBody.luau` | A bot's senses (raycasts) and controls (`Humanoid:Move`, jump), animations, knockback and bounce reactions, wind drift, low-gravity lift and sticky floors (same maths as the client); floors marked `Danger` count as gaps. |
| `Services/SpectateService.luau` | Accepts "I'm watching X" from clients and points their streaming focus at X. |
| `Util/Obstacles.luau` | Ready-made obstacle pieces (sweeper, hammer, spinning disc, moving wall, bounce pad, bumper, checkpoint, finish arch, hazard floor). |
| `Util/StarField.luau` | Glowing pick-ups that spawn at map spots, bob, get grabbed and come back elsewhere. Used by Collection mode and Team mode's collect objective. |
| `Util/CrownZone.luau` | Builds the glowing crown circle (ring, light column, floating crown) that Crown mode moves around. Used by every Crown map. |
| `Util/Build.luau` | Geometry helpers (part, box, disc, zone, sign, spawn grid) and the colour palette. |

## Client (`src/client` -> StarterPlayerScripts.Client)
| File | Purpose |
|------|---------|
| `init.client.luau` | Boots controllers and wires them. |
| `Controllers/InputController.luau` | Dive action (Ctrl/E, X/B, touch DIVE), F3 debug toggle. |
| `Controllers/MovementController.luau` | Drives the local character each frame; public API for knockback, launch, drift. |
| `Controllers/SurfaceEffects.luau` | Bouncy, Knockback, WindZone, LowGravity and Sticky effects on the local character. |
| `Controllers/CameraController.luau` | Zoom range, raised focus, FOV spring, shake. |
| `Controllers/DebugHud.luau` | Movement debug overlay plus server FPS (F3; Studio only unless `Config.Release.DebugHudInLive`). |
| `Controllers/MatchHud.luau` | Match banner, timer, qualified counter, big centre messages, feed. |
| `Controllers/SpectateController.luau` | Spectate panel, switching targets, WATCH button, victory cam. |
| `Controllers/MenuController.luau` | Main menu, panels (Settings, How to Play, and slots filled by `Ui/Panels`), MENU button, queue pill. |
| `Controllers/ResultsController.luau` | Match results card back in the lobby, with XP and coins earned. |
| `Controllers/ProfileController.luau` | Client copy of your profile; sends buy/equip/claim/settings requests. |
| `Controllers/ProfileHud.luau` | Level, XP bar, coins and crowns badge in the lobby. |
| `Ui/ItemGrid.luau` | Category tabs and item tiles used by Shop and Customize. |
| `Ui/Panels/*.luau` | Customize, Shop, Challenges and Leaderboards menu panels. |
| `Settings.luau` | Player options and their Changed signal. |
| `src/first/LoadingScreen.client.luau` | Loading screen (ReplicatedFirst). |
| `Ui/Theme.luau` | Shared UI look (font, colours, panel/label/button builders). |
| `Ui/Panels/Friends.luau` | FRIENDS panel: server type, INVITE FRIENDS, owner bot settings. |

## Tests (`tests/`, run with Lune, not part of the game)
| File | Purpose |
|------|---------|
| `run.luau` | Runs every `*.spec.luau` with Roblox datatypes injected. |
| `TestKit.luau` | Minimal assertions. |
| `*.spec.luau` | Unit tests (movement states, math, round rules, map rotation). |
| `check-place.luau` | Opens the built `.rbxl`: expected scripts exist, every script compiles, every `require` path resolves. |
| `expected-instances.luau` | Extra instances check-place expects, added per phase. |
