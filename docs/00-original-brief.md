# Original design brief (from the owner, Dec 16 2026)

This is the owner's brief, kept verbatim so any agent can check the intent. `01-game-design.md` is the working summary.

---

Tumble Royale — Roblox Game Development

**Project Overview**

You are acting as a senior Roblox game developer, multiplayer engineer, 3D environment designer, gameplay designer, UI/UX designer and quality assurance engineer.

I want you to develop a complete multiplayer Roblox game called Tumble Royale, heavily inspired by the gameplay, competitiveness, humor and replayability of Fall Guys.

The goal is to recreate the general experience of competing through chaotic obstacle courses, survival challenges and elimination rounds until only one player remains. However, create original characters, environments, assets, branding, sounds and visual designs so Tumble Royale has its own identity.

I want this to feel like a professionally developed standalone video game that happens to run on Roblox, not a generic Roblox obstacle course.

**1. Core Gameplay**

Tumble Royale is a multiplayer party battle royale where players compete through multiple randomly selected rounds. Players must run, jump, dive, dodge obstacles, survive environmental hazards and qualify for subsequent rounds. Each round eliminates a portion of the remaining players until one player becomes the champion. A full match should ideally last approximately 8–12 minutes.

The eventual multiplayer structure should be:
* 24 contestants begin the match.
* Round 1: 24 players compete, 16 qualify.
* Round 2: 16 players compete, 10 qualify.
* Round 3: 10 players compete, 5 qualify.
* Final round: 5 players compete, 1 wins.

Dynamically adjust qualification requirements when fewer players participate. Initially, develop and test the game around 12-player matches before increasing capacity to 24.

**2. Multiplayer System**

Develop a reliable, server-authoritative multiplayer system. The system must support: automatic matchmaking; public multiplayer matches; private matches with friends; automatic round progression; randomized map selection; qualification and elimination; spectator mode; match countdowns; automatic return to the lobby; players disconnecting during matches; players joining while a match is already running; persistent player progression.

Design the architecture to eventually support AI contestants that fill empty player slots. For example, if a match requires 24 contestants and only six real players are available, the remaining 18 positions could be occupied by AI contestants. However, prioritize reliable human multiplayer before implementing advanced AI. When bots are introduced, they must behave like believable contestants with different skill levels, reaction times and occasional mistakes. They must navigate obstacles rather than teleport or cheat.

**3. Character Design**

Create original, adorable, rounded cartoon characters with exaggerated proportions and expressive animations. Characters should have: small arms and legs; rounded bodies; smooth animations; expressive faces; funny stumbling animations; satisfying jumping and diving animations; comical elimination reactions; unique victory animations. Do not simply use the default Roblox block character. Use Blender, if available, to create optimized original character models that work correctly with Roblox Studio. Characters must support interchangeable cosmetic components without requiring an entirely new character model for every costume.

**4. Character Movement and Physics**

Character movement is one of the most important aspects of this project. Movement should feel responsive, playful, smooth and predictable enough for competitive gameplay. Implement: running; jumping; diving forward; controlled stumbling; ragdoll reactions; knockback; momentum; moving platform interactions; slippery surfaces; bouncing surfaces; wind effects; collision with obstacles; optional light collisions between contestants. Players should be able to recover quickly after being knocked over. Do not make the physics frustrating, excessively unpredictable or difficult to control on mobile devices. All movement systems must work on PC, mobile and console.

**5. Game Modes**

Develop a modular game mode system that allows new challenges to be added without rewriting the existing multiplayer framework.
* Race Mode: Players race through obstacle courses. The first designated number of players to cross the finish line qualify.
* Survival Mode: Players avoid environmental hazards until enough contestants have been eliminated.
* Team Mode: Players are divided into teams and complete competitive objectives. The losing team is eliminated.
* Collection Mode: Players collect designated objects throughout an arena before time expires.
* Final Mode: The remaining contestants compete in a decisive challenge until one winner remains.

**6. Map Development**

Eventually, I want at least 20 professionally designed maps. However, initially focus on building five highly polished maps before expanding. Every map must have a unique visual identity, interesting obstacles, balanced difficulty and sufficient space for multiplayer. Use Blender for custom models where appropriate, and use Roblox Studio for level assembly, collision systems and gameplay functionality.

* Map 1 — Spin City: rotating platforms, swinging hammers, moving walls, conveyor belts, rotating beams, bouncing pads, multiple routes and shortcuts.
* Map 2 — Last Tile: a survival arena of multiple layers of floating platforms. Platforms disappear shortly after being touched. Players must continuously move and strategically preserve available space. The last surviving contestant wins or qualifies, depending on the round.
* Map 3 — Slime Escape: a vertical obstacle course where dangerous slime continuously rises beneath contestants. Players must navigate obstacles, climb platforms and reach safety before being eliminated.
* Map 4 — Door Disaster: a fast-paced race through multiple rows of doors. Some doors open, others are blocked. Randomize the valid doors every match.
* Map 5 — Jump Frenzy: a circular survival arena with rotating obstacles that gradually increase in speed. Players must jump, dodge and maintain balance as sections become increasingly dangerous.

Future maps: 6 Food Avalanche (dodge enormous rolling food items), 7 Tilt Trouble (unstable balancing platforms), 8 False Footing (hidden paths across floating platforms), 9 Wall Panic (increasingly difficult moving walls), 10 Crown Rush (race toward the championship trophy), 11 Ice Breaker (cracking ice platforms), 12 Factory Frenzy (industrial machinery and conveyor belts), 13 Pirate Panic (moving pirate ships), 14 Space Scramble (low-gravity platforms), 15 Candy Catastrophe (candy-themed race), 16 Volcano Run (escape rising lava), 17 Jungle Jump (ancient temples and jungle obstacles), 18 Toybox Trouble (inside an enormous children's bedroom), 19 Wind Tunnel (powerful fans and wind currents), 20 Championship Mountain (challenging final-round obstacle course).

Do not directly recreate Fall Guys map geometry. Use the general gameplay mechanics as inspiration while designing original layouts and obstacles.

**7. Main Menu and User Interface**

The user interface must feel like a polished commercial video game. Do not use generic Roblox buttons, excessive gradients, cluttered layouts or low-quality placeholder interfaces. Create a beautiful animated main menu featuring the player's customizable 3D character, with buttons PLAY, CUSTOMIZE, SHOP, CHALLENGES, LEADERBOARDS, SETTINGS, HOW TO PLAY. The PLAY button should be the primary visual focus. The background should feature an animated environment showcasing the Tumble Royale universe. Create custom interfaces for: matchmaking; loading screens; round introductions; map previews; countdown timers; qualification counters; eliminations; spectating; victory celebrations; match results; experience progression; cosmetic rewards. Ensure the interface scales correctly across desktop, phones, tablets and consoles.

**8. Character Customization**

Players should eventually be able to customize: body colors; facial expressions; hats; costumes; shoes; gloves; accessories; character patterns; emotes; victory animations; footstep effects; elimination effects. Create original costume collections inspired by themes such as dinosaurs, sharks, penguins, astronauts, pirates, robots, dragons, knights, food, animals, seasonal holidays. Display the player's character in an interactive 3D preview while customizing. Allow players to rotate their character and preview cosmetic combinations before equipping them.

**9. Progression and Rewards**

Create a progression system that encourages players to return without making the game pay-to-win. Include: player levels; experience points; championship victories; cosmetic unlocks; daily challenges; weekly challenges; achievement badges; personal statistics; global leaderboards; seasonal cosmetic collections. Players should earn rewards for participating, qualifying for rounds and winning matches. All competitive gameplay advantages must remain available equally to players. Monetization should primarily focus on optional cosmetics.

**10. Visual Design**

A highly polished, colorful, stylized 3D art direction: rounded geometry; vibrant colors; smooth materials; professional lighting; beautiful environmental effects; animated backgrounds; clear obstacle visibility; satisfying particle effects; carefully designed environmental details. Avoid making the game look like an ordinary Roblox obby assembled from basic colored blocks. Every environment should look intentionally designed by a professional game development studio. Prioritize consistent artistic direction and optimized assets rather than unnecessarily high polygon counts.

**11. Sound Design**

Satisfying and distinctive audio feedback, original or properly licensed, for: jumping; diving; landing; collisions; bouncing; qualification; elimination; countdown timers; victory celebrations; menu navigation; environmental hazards. Background music should be energetic, playful and appropriate for competitive party gameplay. Do not copy Fall Guys music or sound effects.

**12. Performance and Optimization**

The game must run smoothly on lower-powered mobile devices as well as desktop computers. Use: optimized meshes; simplified collision geometry; efficient texture usage; object pooling where useful; efficient multiplayer replication; appropriate network ownership; streaming where appropriate; optimized obstacle scripts; efficient memory management; server-authoritative gameplay validation. Avoid unnecessary physics calculations, excessive particles and scripts running continuously without a legitimate purpose. Never sacrifice gameplay responsiveness simply to make an environment look more detailed.

**13. Security and Data Persistence**

Secure server-side systems for: player progression; currency; cosmetic ownership; equipped items; match results; experience points; championship victories; leaderboards; purchases. Never trust client-provided currency values, match results or qualification claims. Implement appropriate validation, rate limiting and exploit prevention. Use reliable Roblox data persistence practices, including retries, error handling and protection against accidental data loss.

**14. Development Workflow**

Do not attempt to implement every feature simultaneously. Develop the project in this order:
* Phase 1: Project architecture, character movement and camera.
* Phase 2: Multiplayer lobby, round management and qualification systems.
* Phase 3: First playable obstacle course.
* Phase 4: Remaining four initial maps and randomized map rotation.
* Phase 5: Spectator mode, elimination and championship systems.
* Phase 6: Professional menus and user interfaces.
* Phase 7: Character customization and persistent progression.
* Phase 8: AI contestants and advanced matchmaking.
* Phase 9: Additional maps, game modes and cosmetic collections.
* Phase 10: Optimization, security testing, bug fixing and release preparation.

Each phase must be tested before proceeding to the next. Do not introduce unnecessary complexity into the initial prototype.

**15. Knowledge Management and Documentation**

Use the existing Roblox Game Development Obsidian Knowledge Folder, if accessible, to maintain documentation, with a dedicated Tumble Royale section: game design document; technical architecture; development roadmap; script documentation; map documentation; asset inventory; known bugs; testing results; completed features; upcoming features; design decisions; performance benchmarks. Update it as meaningful development changes are made. It should allow another AI development agent to take over the project without losing important context.

**16. Quality Assurance**

Act as both the developer and a separate critical QA reviewer. Regularly review for: gameplay bugs; broken animations; multiplayer synchronization issues; unfair obstacle mechanics; mobile control problems; exploits; performance problems; data persistence issues; UI scaling issues; unfinished assets; poor visual consistency. Test with multiple simulated players whenever possible. Do not claim a feature has been tested or completed unless it actually has. If something requires manual interaction inside Roblox Studio or another application that you cannot access, provide clear instructions instead of pretending it was completed.

**17. Final Expectations**

Prioritize in this exact order: 1 fun gameplay, 2 responsive character movement, 3 reliable multiplayer, 4 replayability, 5 professional visual quality, 6 performance, 7 customization, 8 long-term progression, 9 additional content, 10 monetization.

Do not build a massive, unfinished game. Build a smaller, exceptionally polished game first and gradually expand it. Make reasonable development decisions independently. The objective: create the most enjoyable, polished and addictive Fall Guys-inspired experience you can build on Roblox, while establishing Tumble Royale as its own original game.

---

**Later instructions from the owner (same day):** put everything in a GitHub repo so Claude Code can take over later; keep working through the phases, then keep adding maps and game modes; make it easy for Claude Code to read and implement.
