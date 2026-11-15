# roblox-game-1

A first-person dreamcore exploration game: a handful of quiet, liminal worlds joined by glowing
doorways. Synced into Roblox Studio with [Rojo](https://rojo.space).

## Sync into Studio
1. In Terminal, in this folder, run: `rojo serve`
2. In Roblox Studio, open your place, open the Rojo plugin, and click **Connect**.

## Controls
Built for phones first; keyboard and mouse also work.

| Action | Phone / tablet | Keyboard |
| --- | --- | --- |
| Walk | Left thumbstick | W / A / S / D |
| Look | Drag the screen | Mouse |
| Jump | Jump button | Space |
| Run | Tap **Run** (on/off; stops when you stand still) | Hold Shift |
| Crouch | Tap **Crouch** (on/off) | C |

Walk into a glowing doorway to travel to another world.

## The worlds
- **The Meadow** (start): an endless grassy plain with doors standing in the grass. It loops, so you can never reach the edge.
- **The Playrooms**: an empty indoor play space with slides, a ball pit and a long corridor of arches.
- **The Skyway**: a swerving glass tunnel through the clouds, with grass underfoot and bubbles in the air.
- **The Blooming Line**: a station at golden hour, and a train with a meadow growing inside it.

## What's in it
- `src/shared/Worlds.luau`: the list of worlds, with each one's name, position, and light / fog / colour settings.
- `src/shared/Config.luau`: movement and camera numbers.
- `src/server/worlds/`: one file per world that builds it out of parts, plus `Kit.luau` (shared building blocks).
- `src/server/Map.server.luau`: clears Workspace, builds the worlds, and runs the doorways.
- `src/server/Characters.server.luau`: spawns players as classic (R6) avatars.
- `src/client/Atmosphere.client.luau`: per-world lighting, the world title, and the white fade between worlds.
- `src/client/`: also first-person camera bob, sprint / crouch, and the walk animation player.

## Adding a world
1. Add an entry to `Worlds.List` in `src/shared/Worlds.luau` (pick an Origin at least 3000 studs from the others).
2. Add `src/server/worlds/<Name>.luau` that builds it and returns where players arrive.
3. Put a `Kit.portal(...)` to it in another world.

## Workspace is a scratch area
When the game starts, everything left in **Workspace** is removed, so you can drop assets there to look at
them or export them. To keep something in the game, put it in a Workspace folder named **Keep**.

## Credits
Walk cycles from a Creator Store pack compiled by wifonn: Walk1 by haynob, Walk2 by emm1gar,
Walk3 by Gusthavuo777, Walk4 by roblox_boi8913.

File naming: `.server.luau` = Script, `.client.luau` = LocalScript, plain `.luau` = ModuleScript.
