# roblox-game-1

A blaster arena with parkour courses, synced into Roblox Studio with [Rojo](https://rojo.space).

## Sync into Studio
1. In Terminal, in this folder, run: `rojo serve`
2. In Roblox Studio, open your place, open the Rojo plugin, and click **Connect**.

## What's in it
- `src/shared/Config.luau`: damage, fire rate, ammo and other settings to tweak.
- `src/server/Blaster.server.luau`: makes the Blaster tool and handles every shot.
- `src/server/Stats.server.luau`: Kills / Deaths / Courses leaderboard and spawn protection.
- `src/server/Map.server.luau`: builds the arena, cover, spawns and two lava parkour courses.
- `src/client/Blaster.client.luau`: click to shoot, R to reload, ammo counter.

File naming: `.server.luau` = Script, `.client.luau` = LocalScript, plain `.luau` = ModuleScript.
