# Working on this game

## Workflow for 3D models
Whenever a 3D model is needed for the game:
1. Claude provides the model file (`.glb` or `.rbxm`), in `assets/source/`, and sends it to the user.
2. The user imports it into Studio and uploads it to **Toolbox > My Models**.
3. The user sends back the asset ID. Claude adds it to `Config.Assets` (or a new entry there) and pushes.
4. The game loads the model by ID at runtime (see `src/server/AssetLoader.luau`).

Do not ask the user to drag models into ReplicatedStorage. Keep the source files in `assets/source/`.

## Other notes
- Rojo syncs code and project structure only. Imported 3D models come through Toolbox IDs.
- Publishing uploads whatever is in Studio, so `git pull` and Rojo sync before publishing.
