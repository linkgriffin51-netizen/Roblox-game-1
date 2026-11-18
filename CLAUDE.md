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

## 3D models and sounds
No uploading or asset IDs. Put the file in `godot/assets/` (`.glb` for models, `.ogg`/`.wav` for sound),
keep the source/builder scripts in `assets/source/`, and load it from code with `load("res://assets/...")`.
For models made in Blender, Claude builds them with `bpy` in the scratchpad, exports `.glb`, and sends the file.

## Testing here
A Godot 4.4 binary can be downloaded and run headless/with xvfb in the cloud session:
`xvfb-run -a godot --rendering-method gl_compatibility --rendering-driver opengl3 --path godot -s test.gd`
(use `--import` first). Screenshots from `root.get_texture().get_image()` work.

## Project layout
- `godot/scripts/`: `world.gd` (scene, sky, flow), `platform.gd`, `player.gd`, `menu.gd`, `inventory*.gd`, `orb_view.gd`, `hotbar.gd`, `glass.gd`.
- `godot/shaders/`: glass panel, orb glass, bokeh blur.
- `godot/assets/`: models (inventory orb, sofa).
