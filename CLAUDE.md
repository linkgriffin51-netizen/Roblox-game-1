# Working on this game

The game is a Godot 4 project in `godot/` (GDScript, Compatibility renderer). The old Roblox version is
kept in git history (last commit that has it: `0b0da25`).

## How the user works
- Claude writes code and pushes to GitHub; the user runs `git pull` in `~/Desktop/water-dreams` and
  presses play in Godot (it reloads changed files when the window regains focus).
- If `git pull` complains about untracked `.uid` / `.import` files, delete them with `git clean -fd godot` and pull again.
- The user's Mac (2014 MacBook Pro, Intel Iris, macOS 11.7, Godot 4.7.2) CRASHES when Godot uses Vulkan/Metal
  (`MTLHeapDescriptor ... Placement heap type is not supported`). Always open the editor with OpenGL:
  double-click `open-godot.command` (runs Godot with `--rendering-driver opengl3 --rendering-method gl_compatibility`).
- Mouse and keyboard only (mobile was dropped).
- Game design (the user's plan): a Frutiger Aero delivery game. The hub is the field + glass house + blue buddy (a vendor for cosmetics, upgrades, furniture). The player is the same buddy in GRAY (third person, left-drag camera). A Frutiger Aero town to deliver packages in; pay depends on weight and number of packages; currency is little green glossy bubble stars.

## 3D models and sounds
No uploading or asset IDs. Put the file in `godot/assets/` (`.glb` for models, `.ogg`/`.wav` for sound),
keep the source/builder scripts in `assets/source/`, and load it from code with `load("res://assets/...")`.
For models made in Blender, Claude builds them with `bpy` in the scratchpad, exports `.glb`, and sends the file.

## Testing here
A Godot 4.4 binary can be downloaded and run headless/with xvfb in the cloud session:
`xvfb-run -a godot --rendering-method gl_compatibility --rendering-driver opengl3 --path godot -s test.gd`
(use `--import` first). Screenshots from `root.get_texture().get_image()` work.

## Project layout
- `godot/scripts/`: `world.gd` (scene, sky, flow), `field.gd` (green hills + height-map collision), `house.gd` (loads `assets/House.glb`, materials by name prefix White_/Aqua_/Glass_/Lamp_/Floor_, wall collision; door faces -Z), `moat.gd` (moat water: Gerstner waves in `shaders/moat_water.gdshader`, ripple sim on the CPU uploaded as an RF ImageTexture, wake/splash, bridge from `assets/Bridge.glb` + collision), `moat_shape.gd` (shared moat geometry; the field digs it out), `platform.gd`, `player.gd` (third person: gray buddy model, camera anchored to him and orbited by left-drag, hop + hand sway; emits `clicked`), `menu.gd`, `inventory*.gd`, `orb_view.gd`, `hotbar.gd`, `glass.gd`.
- `godot/shaders/`: glass panel, orb glass, house glass, water fabric (sofa), bokeh blur.
- Furniture: `assets/source/build_furniture.py` -> `godot/assets/Furniture.glb`, loaded by `house.gd` (`_build_furniture`: omni light in the lamp, AABB boxes for collision). Extra name prefixes: Bondi_ (translucent plastic), Chrome_, Screen_ (`shaders/aero_screen.gdshader`, needs UVs).
- Buddy NPC: `godot/scripts/buddy.gd` (bobbing parts, aim+click talk, 3D bubble from a GDScript soft_box mesh, `shaders/buddy_glass.gdshader`, `shaders/chat_bubble.gdshader`), model `assets/source/build_buddy.py` -> `godot/assets/Buddy.glb` (parts Buddy_Body/Head/HandL/HandR, each on its own origin). Placed in `world.gd` (BUDDY_SPOT). Text is typed out (TYPE_SPEED) with `sfx/bubble_type.ogg` per letter; `bubble_open.ogg` / `bubble_close.ogg` for the bubble. These three are synthesised in code (`assets/source/sfx_synth/make_bubble_sounds.py`) and the user likes them, so they are final: keep them (don't replace them with ElevenLabs versions unless asked). The ElevenLabs connector failed to connect once; the user will sort that out later for future sound design.
- Stars (money): `wallet.gd` (count + one-time flags, saved to `user://water_dreams_save.cfg`; created in `world.gd` as `world.wallet`), `star_coin.gd` (procedural puffy star mesh + `shaders/star_glass.gdshader`, green glass), `star_hud.gd` (top-left glass pill with a spinning 3D star and the count). The buddy's dialogue is a list of lines (`_conversation()` in `buddy.gd`; click advances); the first time, line 2 "Here, this will give you a head start." gives 50 stars that fly from him to the player (`give_stars`, flag `buddy_head_start`). Shop/wardrobe: `cosmetics.gd` (catalog: body colours, `Cosmetics.apply(player, wallet)`), `cosmetics_ui.gd` (glass window; shop opened by `buddy.shop_requested` after the head start, wardrobe on the I key), `buddy_preview.gd` (little 3D buddy on each card); owned = wallet flag `own_color_<id>`, worn = wallet value `body_color`; `player.set_body_color`. The inventory orb opens only from its top-right button (Tab/B removed). Water sounds (ElevenLabs text-to-sound, raw takes + the slicing script in `assets/source/water_sfx/`): `sfx/water_wade_1-5.ogg` (light sloshing steps, played from `player.gd` while `water_depth > 0.15`, lower/louder when deep or sprinting), `water_splash_small_1-4.ogg` + `water_splash_big.ogg` (`player.water_splash(speed)`, called by `moat.gd` when you land in the water; big above `BIG_SPLASH_SPEED`), `water_exit.ogg` (`player.water_exit`, leaving deeper water). `sfx/star_collect.ogg` is synthesised by `assets/source/sfx_synth/make_star_sounds.py`.
- Main-menu desktop (`backdrop.gd`): the user's painted sky/hills picture (`assets/source/menu_bg/MenuArt.png`) split by `build.py` + `sprites.py` into `godot/assets/menu/plate.jpg` (clouds painted out), `cloud_N.png` (each cloud with alpha, they drift right and wrap like the old procedural clouds, table `CLOUDS` in backdrop.gd) and `foreground.png` (hills + water, drawn over the clouds). The safety check allows exactly these images (user-approved); re-run the two scripts if the picture changes and update `CLOUDS`.
- Delivery town + truck: `truck.gd` (parked `assets/Truck.glb`, click when near -> `travel_requested`; hub one at `world.TRUCK_SPOT`, left of the bridge), `travel_screen.gd` (4 s loading screen: the truck model drives across in a SubViewport, wheels = meshes named *Wheel*, bubbles, loading bar; `sfx/truck_start.ogg` / `truck_arrive.ogg` from ElevenLabs, raw takes in `assets/source/truck_sfx/`), `town.gd` (road north-south, 6 lots from the user's sketch, `TownHouses.glb` groups TownHouse_1..6 with porch facing local +X, trimesh collision, paths; `PorchSeat_<n>` empties mark where porch characters will sit), `town_ground.gd` (flat plains + mountain rim). `world.gd` keeps the hub under `_hub` and the town under `_town` and swaps which one is in the tree (`_travel`, `_switch_area`); `area_music.active` is off in town. Models: `assets/source/town/` (`aero_kit.py` shared shapes, `build_truck.py`, `build_town_houses.py`); `house.gd style()` also knows Lime_ and Dark_.
- Town music: `godot/assets/music/town_area.ogg` (ElevenLabs music, instrumental mall-style Frutiger Aero, source `assets/source/TownMusic.mp3`, end crossfaded 4 s into the start for a seamless loop, 176 s) played by a second `AreaMusic` in `world.gd` (`_town_music`, active only while in the town; the hub's `_music` is the opposite). The ElevenLabs music settings showed "Instrumental: False" even with "no vocals" in the prompt, so check any new track for vocals.
- Customers: `customer.gd` (the Buddy.glb model at 0.62 scale in its own colour, bobbing parts, turns up to 1 rad to watch the player; no dialogue yet) added by `town.gd` at each house's `PorchSeat_<n>` marker, colours in `CUSTOMER_COLORS` (pink, purple, yellow, red, teal, lime).
- Stamina: `player.gd` (`stamina` 0-1, `exhausted`, `sprinting`; `_update_stamina`; constants STAMINA_DRAIN/REGEN, REGEN_DELAY 0.6 s, EXHAUST_DELAY 2.5 s, RUN_AGAIN_AT; after running dry you must let go of Shift once) and `stamina_hud.gd` (green glass bar bottom left, fades when full, pulses when out of breath).
- Bridge model source: `assets/source/build_bridge.py` (numbers must match `moat.gd`).
- House model source: `assets/source/build_house.py` (Blender bpy; squircle walls, numbers must match `house.gd`).
- `godot/assets/sky/sky_panorama.jpg`: the skybox, built by `assets/source/sky/build_sky.py` from `SkyArt.png` (the user approved this one image; the safety check allows only it). The painting is wrapped 140 degrees round the horizon, the rest filled with clouds cut from the painting itself.
- `godot/assets/`: models (inventory orb, sofa); `godot/assets/sfx/`: footstep clips (from `assets/source/GlassSteps.mp3`; the earlier set was `Footsteps.mp3`), `ui_click.ogg`, `startup_chime.ogg`, `jump.ogg` (ElevenLabs, sources in `assets/source/`); `godot/assets/music/main_area.ogg`: field + house soundtrack (from `assets/source/MainAreaMusic.mp3`, end crossfaded into start for a seamless loop), played by `area_music.gd` only inside its area.

## Why textures are never VRAM-compressed (important)
Godot 4.7 on the user's Mac crashes (`MTLHeapDescriptor ... Placement heap type is not supported`, via `vkAllocateMemory`
in an import worker thread) when it imports a texture with VRAM compression, because that uses a GPU compute path (Vulkan/Metal)
their old Intel Iris cannot do. `project.godot` has `[importer_defaults] texture` set to lossless (`compress/mode=0`,
`detect_3d/compress_to=0`) so all textures import without the GPU. Keep it that way.
If the crash returns, delete leftover `godot/assets/*_*.jpg` + `*.import` files and `godot/.godot`.

## Before EVERY push that touches `godot/`
Run `tools/check-godot-safe.sh`. It must print `OK`. It guards against the known crash (GPU texture compression, Vulkan/Metal paths).
Never enable VRAM compression, GPU particles/compute shaders, `RenderingDevice`, or change the renderer from `gl_compatibility`
without telling the user first. If a new asset adds textures, check its `.import` shows `compress/mode=0` before pushing.
