# roblox-game-1

A third-person shooter set in a concrete compound, synced into Roblox Studio with [Rojo](https://rojo.space).

## Sync into Studio
1. In Terminal, in this folder, run: `rojo serve`
2. In Roblox Studio, open your place, open the Rojo plugin, and click **Connect**.

## Controls
- **Click (hold)**: shoot the rifle. **R**: reload.
- **1 / 2 / 3**: Rifle, Grapple, Med Kit.
- **Shift (hold)**: sprint. **C**: crouch / stand.
- **Grapple**: click a surface to pull yourself to it. **Space** lets go.
- **Vans**: put your tool away, walk up and click. W/A/S/D to drive, Space to get out.

## What's in it
- `src/shared/Config.luau`: every number worth tweaking (damage, speeds, which walk cycle, and so on).
- `src/server/Map.server.luau` + `MapBuilder.luau`: clears Workspace, then builds the map.
- `src/server/Characters.server.luau`: spawns players as classic (R6) avatars with 100 health.
- `src/server/Weapons.server.luau`: Rifle, Grapple and Med Kit.
- `src/server/Dummies.server.luau`: target dummies with health bars.
- `src/server/Vehicles.server.luau`: drivable vans next to each spawn.
- `src/server/Stats.server.luau`: Kills / Deaths leaderboard.
- `src/server/Aura.server.luau`: the aura every player wears.
- `src/client/`: controls, the walk animation player, and the on-screen health and ammo display.
- `assets/`: models and animations brought in from the Creator Store (checked for hidden scripts first).

## Workspace is a scratch area
When the game starts, everything left in **Workspace** is removed, so you can drop assets there to look at
them or export them. To keep something in the game, put it in a Workspace folder named **Keep**.

## Credits
Walk cycles from a Creator Store pack compiled by wifonn: Walk1 by haynob, Walk2 by emm1gar,
Walk3 by Gusthavuo777, Walk4 by roblox_boi8913.

File naming: `.server.luau` = Script, `.client.luau` = LocalScript, plain `.luau` = ModuleScript.
