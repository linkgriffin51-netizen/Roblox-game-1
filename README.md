# roblox-game-1

Scripts for this Roblox game, synced into Studio with [Rojo](https://rojo.space).

## Sync into Studio
1. In Terminal, in this folder, run: `rojo serve`
2. In Roblox Studio, open your place, open the Rojo plugin, and click **Connect**.

Code lives in `src/`:
- `src/server` → ServerScriptService.Server (`.server.luau` = Script)
- `src/client` → StarterPlayerScripts.Client (`.client.luau` = LocalScript)
- `src/shared` → ReplicatedStorage.Shared (`.luau` = ModuleScript)
