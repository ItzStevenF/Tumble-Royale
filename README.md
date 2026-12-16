# Tumble Royale

An original party battle royale for Roblox: up to 24 wobbly contestants race and survive through random rounds until one champion is left.

**Status:** Phases 1-10 (movement and camera; lobby, rounds and qualification; Spin City; Last Tile, Slime Escape, Door Disaster, Jump Frenzy and Survival mode; spectating, placement and the championship; menus, loading screen, settings and the PLAY queue; saved progress, levels, coins, cosmetics shop, challenges and leaderboards; AI contestants and private-server matchmaking; Team mode with Color Clash, Food Avalanche, Tilt Trouble and two cosmetic collections; movement cheat checks, remote limits, a performance watch and release prep) are written and build-checked but **not yet tested in Roblox Studio**. See `docs/03-roadmap.md`.

## Quick start (Mac)
```bash
curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash   # once
rokit install            # installs Rojo, Selene, StyLua, Lune at the pinned versions
rojo serve               # then in Studio: Rojo plugin > Connect
```
Or build a place file: `rojo build -o build/TumbleRoyale.rbxl` and open it in Studio.

Studio test steps and per-phase checklists: `docs/06-testing.md`.

## For AI agents
Start with `CLAUDE.md`.

## Docs
| File | What |
|------|------|
| `docs/00-original-brief.md` | The owner's full design brief |
| `docs/01-game-design.md` | Working game design summary |
| `docs/02-architecture.md` | How the code is organised |
| `docs/03-roadmap.md` | Phases and status |
| `docs/04-scripts.md` | Every script, one line each |
| `docs/05-known-issues.md` | Known bugs and risks |
| `docs/06-testing.md` | How to test + checklists + results log |
| `docs/07-design-decisions.md` | Why things are the way they are |
| `docs/08-map-building-guide.md` | Tags and attributes for building maps |
| `docs/09-release-checklist.md` | Steps to publish, with the owner's own steps marked |
