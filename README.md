# roblox-game-1

A first-person shooter set in a concrete compound, synced into Roblox Studio with [Rojo](https://rojo.space).

## Sync into Studio
1. In Terminal, in this folder, run: `rojo serve`
2. In Roblox Studio, open your place, open the Rojo plugin, and click **Connect**.

## Controls
| Action | Keyboard / mouse | PS5 controller |
| --- | --- | --- |
| Shoot / use item | Click (hold for rifle) | R2 |
| Switch item | 1 / 2 / 3 | L1 / R1 |
| Sprint | Shift (hold) | L2 (hold) |
| Crouch / stand | C | Circle |
| Reload | R | Square |
| Jump / let go of grapple | Space | Cross |
| Get in a van (tool put away) | Click the van, or E | Square at the prompt |
| Drive | W / A / S / D | Left stick |

## What's in it
- `src/shared/Config.luau`: every number worth tweaking (damage, speeds, which walk cycle, and so on).
- `src/server/Map.server.luau` + `MapBuilder.luau`: clears Workspace, then builds the map.
- `src/server/Characters.server.luau`: spawns players as classic (R6) avatars with 100 health.
- `src/server/Weapons.server.luau`: Rifle, Grapple and Med Kit.
- `src/server/Enemies.server.luau`: enemy soldiers that patrol, spot players and shoot back.
- `src/server/Combat.luau` + `ToolFactory.luau`: shooting and tool models shared by players and enemies.
- `src/server/Vehicles.server.luau`: drivable vans next to each spawn.
- `src/server/Stats.server.luau`: Kills / Deaths leaderboard.
- `src/server/Aura.server.luau`: the aura every player wears.
- `src/client/FirstPerson.client.luau`: first-person camera, walking bob, and the gun drawn in front of you.
- `src/client/`: also controls, the walk animation player, and the on-screen health and ammo display.
- `assets/`: models and animations brought in from the Creator Store (checked for hidden scripts first).

## Workspace is a scratch area
When the game starts, everything left in **Workspace** is removed, so you can drop assets there to look at
them or export them. To keep something in the game, put it in a Workspace folder named **Keep**.

## Credits
Walk cycles from a Creator Store pack compiled by wifonn: Walk1 by haynob, Walk2 by emm1gar,
Walk3 by Gusthavuo777, Walk4 by roblox_boi8913.

File naming: `.server.luau` = Script, `.client.luau` = LocalScript, plain `.luau` = ModuleScript.
