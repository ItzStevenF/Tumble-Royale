# Game design (working summary)

Source of truth for intent: `00-original-brief.md`.

## Pitch
Up to 24 rounded, wobbly contestants race and survive through randomly picked rounds. Each round cuts the field until one champion is left. Matches last 8 to 12 minutes. Funny, readable, fair, and quick to jump back into.

## Match structure (target)
| Round | Players in | Qualify |
|------|-----------|---------|
| 1 | 24 | 16 |
| 2 | 16 | 10 |
| 3 | 10 | 5 |
| Final | 5 | 1 |

With fewer players the counts scale down (see `src/shared/MatchRules.luau` once Phase 2 lands). Development targets 12-player matches first.

## Core verbs
Run, jump, dive, get knocked over, get up fast. Movement must work equally on PC, mobile and console.

| Action | PC | Gamepad | Touch |
|-------|----|---------|-------|
| Move | WASD / arrows | Left stick | Thumbstick |
| Jump | Space | A | Jump button |
| Dive | Left Ctrl or E | X or B | DIVE button |
| Get up faster | Space (mash) | A (mash) | Jump (mash) |
| Camera | Right-drag / mouse | Right stick | Drag |

## Movement feel (Phase 1)
- Run speed ramps 15 to 23 studs/s over 0.35 s: quick to start, momentum at full speed.
- Jump 7.6 studs high, slightly floaty gravity (170). Coyote time and jump buffer (0.12 s each) make jumps forgiving.
- Dive: forward lunge (40 studs/s), one per airtime, short belly slide, quick get-up. Crosses gaps a jump can't.
- Knockback: small pushes just move you; big hits knock you over for 0.45 to 1.4 s depending on strength. Mashing jump gets you up sooner. 0.6 s grace after getting up so you can't be chain-stunned.
- Very hard landings cause a short stagger (slower for 0.25 s), never a full knock-over.

## Round types (game modes)
Race, Survival, Team, Crown (stand in the moving gold circle), Hot Bomb (pass the ticking bomb before time runs out), Collection (grab glowing stars around an arena), Pad Grab (when the pads light up, stand on one; no pad and you're out), Freeze Tag (a few Frosters freeze runners on touch; stand next to a frozen runner to thaw them), Final. Each mode is a module with the same interface so new modes plug in without touching the round system (`02-architecture.md`).

## Maps
First five: Spin City (race), Last Tile (survival), Slime Escape (race/survival), Door Disaster (race), Jump Frenzy (survival/final). Then more from the brief: Phase 9 added Food Avalanche (race), Tilt Trouble (race) and Color Clash (team). After Phase 10: False Footing (race), Wall Panic (race), Crown Rush (crown), Ice Breaker (survival), Factory Frenzy (race), Wind Tunnel (race), Pirate Panic (race), Space Scramble (race), Candy Catastrophe (race), Volcano Run (race, falls knock you out), Jungle Jump (race), Toybox Trouble (race), Championship Mountain (race, finals only), Bomb Bowl (Hot Bomb), Star Catcher (Collection), Splash Square (team), Crown Carousel (crown), Frosty Fuse (Hot Bomb), Comet Hill (Collection), Spotlight Stage (survival, can be the final), Firefly Field (team: catch fireflies), Raft Riot (survival, can be the final), Shade Shift (survival, can be the final), Bubble Bath Bash (race), Party Plaza (Pad Grab, can be the final), Pinball Palace (Pad Grab, can be the final), Rooftop Rush (race), Clockwork Crown (crown), Seesaw Showdown (hot bomb), Pearl Reef (collection), Temple Tiles (team), Treadmill Tumble (survival), Snowdrift Yard (Freeze Tag), Hedge Hollow (Freeze Tag), Midnight Museum (race: freeze when the Watchman's eye turns red), Lily Lagoon (Pad Grab, can be the final), Meteor Meadow (survival, can be the final), Lighthouse Isle (crown), Honey Hive (collection), Boombox Ballroom (Hot Bomb), Skate Splat (team), Mushroom Grove (Freeze Tag), Dodgem Derby (Pad Grab), Pillow Fort (Crown), Orchard Rush (Collection), Sky Garden (Hot Bomb), Pendulum Pier (survival), Crystal Quarry (team), Bakery Bustle (race), Bouncy Castle (Freeze Tag), Grand Clock (Pad Grab), Sushi Spin (Collection), Sandcastle Siege (Crown), Weathervane Hill (survival, can be the final). All layouts original.

## Art direction
Rounded shapes, saturated party colours, soft lighting, clear obstacle readability (hazards warm: orange/pink; safe floors cool: lilac/white). Custom characters (Blender) come in Phase 7; until then default avatars stand in.
