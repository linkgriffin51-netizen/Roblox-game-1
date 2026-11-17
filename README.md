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
| Sip coffee | Tap the screen (coffee in hand) | Click |
| Throw coffee | Hold, look where to throw, let go | Hold click, aim, release |
| Hold an item | Tap it in the hotbar | Click it, or 1-6 |
| Inventory | Glass button, top right | Tab or B |
| Move items | With the inventory open, drag to spin the orb; tap an item to send it to the hotbar, or a hotbar item to put it away | Same, with the mouse |

Walk into a glowing doorway to travel to another world.

## The worlds
- **The Meadow** (start): an endless grassy plain with doors standing in the grass, a fountain, and a pond you can swim in. It loops, so you can never reach the edge.
- **The Playrooms**: an empty indoor play space with slides, a ball pit and a long corridor of arches.
- **The Skyway**: a swerving glass tunnel through the clouds, with grass underfoot and bubbles in the air.
- **The Blooming Line**: a station at golden hour, and a train with a meadow growing inside it.

## What's in it
- `src/shared/Worlds.luau`: the list of worlds, with each one's name, position, and light / fog / colour settings.
- `src/shared/Config.luau`: movement and camera numbers.
- `src/server/worlds/`: one file per world that builds it out of parts, plus `Kit.luau` (shared building blocks).
- `src/server/Map.server.luau`: clears Workspace, builds the worlds, and runs the doorways.
- `src/server/Characters.server.luau`: spawns players as classic (R6) avatars.
- `src/server/Coffee.server.luau` + `src/shared/CoffeeCup.luau`: the iced coffee item, sips, throwing, the lid popping and pouring.
- `src/client/Coffee.client.luau`: tap / hold controls, the cup in front of the camera, the aiming arc, and spilled-coffee drops and puddles.
- `src/server/Inventory.server.luau` + `src/client/Inventory.client.luau`: the hotbar, the inventory button and window (inventory survives respawning).
- `src/client/InventoryOrb.luau` + `src/shared/OrbMath.luau`: the inventory as a spinning glass orb; slots near the middle rise into bubbles.
- `src/first/Menu.client.luau`: the start menu (retro desktop with a liquid-glass "play" app) and the 5-second loading screen. Runs from ReplicatedFirst so it shows first.
- `src/first/Glass.luau`: the liquid-glass look shared by every button and panel.
- `src/client/Bokeh.luau`: while the inventory is open, the world goes out of focus and its lights become soft bokeh discs.
- `src/server/WaterBending.server.luau` + `src/client/WaterBending.client.luau`: the Water Bending item (starts in your inventory). Hold it and tap to throw a ball of water, simulated by the water engine.
- `src/client/Flowers.client.luau`: makes the dandelion stems sway and bend when you walk through them.
- `src/client/Atmosphere.client.luau`: per-world lighting, the world title, and the white fade between worlds.
- `src/client/`: also first-person camera bob, sprint / crouch, and the walk animation player.

## Water engine
`src/shared/Water/` is a self-contained water engine. It's used for the Meadow's fountain and swimmable pond, and it can be copied into any other Roblox game.

- **Surfaces** (`Surface.luau`): lakes, ponds and pools with rolling waves, ripples that spread and bounce off the shore (people wading make them too), shallow-to-deep colour, foam, and reflections.
- **Liquid** (`Liquid.luau`): water that pours, sprays and splashes. Hundreds of drops flow together like real liquid and are drawn as one smooth surface, not balls. Drops that fall into a lake disappear into it with a ripple.
- **Quality**: `Config.Water.Quality` (`"Auto"` = Low on phones, Medium on computers). The detailed numbers are in `src/shared/Water/Settings.luau`.

**Before publishing:** Creator Dashboard → your experience → turn on **Enable Mesh / Image APIs**. Without it the water is invisible in the live game (Studio works either way).

Using it in code:
- Server: `Water.createSurface{...}`, `Water.createEmitter{...}`, `Water.makeSwimmable(surface, terrain)`. See `Meadow.luau` for examples.
- Client (after `Water.start()`): `Water.splash(position, velocity, amount)`, `Water.ripple(position, strength)`, `Water.levelAt(position)`.
- No code: tag a part `WaterSurface` or `WaterEmitter`. The attributes are listed at the top of `src/shared/Water/init.luau`.

If the poured water looks inside out (you can see through its near side), set `FlipLiquidFaces = true` in `Settings.luau`.

## Adding a world
1. Add an entry to `Worlds.List` in `src/shared/Worlds.luau` (pick an Origin at least 3000 studs from the others).
2. Add `src/server/worlds/<Name>.luau` that builds it and returns where players arrive.
3. Put a `Kit.portal(...)` to it in another world.

## Imported 3D models
Models made outside Roblox can't be synced by Rojo; they're imported once in Studio and the code finds them.

### Your 3D models (dandelions and the inventory orb)
The game loads these straight from your Toolbox **My Models** by asset ID; nothing needs to be dragged into the place.

1. In Studio: **Home → Import 3D**, pick the `.glb` (`assets/source/Dandelions.glb` and `assets/source/InventoryOrb.glb`), and upload it so it appears in **Toolbox → My Models**. (Or import it into the place, then **Edit → Save to Roblox** as a model.)
2. Get each model's asset ID: on **create.roblox.com → Creations → Models**, open the model. The number in its address (`…/asset/123456789`) is the ID.
3. Paste the numbers into `src/shared/Config.luau` under `Config.Assets` (`DandelionsId`, `InventoryOrbId`), commit, and push.
4. Publish. The dandelion model is loaded when the world is built, and the orb arrives a few seconds after the game starts.

Without IDs, the game uses a copy of each model that's in the place (`ReplicatedStorage`, any folder). If neither is found, the train uses simple flowers and the inventory uses the flat orb, and the Output window says which.

## Adding a 3D model (the workflow)
1. Claude makes the model file and puts it in `assets/source/`.
2. Import it into Studio and upload it to **Toolbox → My Models**.
3. Send Claude the asset ID; it goes in `Config.Assets` in `src/shared/Config.luau`.

### Bubble gun
`assets/source/BubbleGun.glb` is the bubble blowing gun (green body, blue accents, smooth shapes, about 12,800 triangles).
Upload it to **Toolbox → My Models**, send Claude the ID, and it goes in `Config.Assets.BubbleGunId`.
Until then a plain placeholder gun is used and the Output window says so. Every player starts with the gun in their inventory.

## Workspace is a scratch area
When the game starts, everything left in **Workspace** is removed, so you can drop assets there to look at
them or export them. To keep something in the game, put it in a Workspace folder named **Keep**.

## Credits
Dandelion model: [Poly Haven](https://polyhaven.com), CC0.
Walk cycles from a Creator Store pack compiled by wifonn: Walk1 by haynob, Walk2 by emm1gar,
Walk3 by Gusthavuo777, Walk4 by roblox_boi8913.

File naming: `.server.luau` = Script, `.client.luau` = LocalScript, plain `.luau` = ModuleScript.
