#!/bin/bash
# Opens the game in the Godot editor using OpenGL only (this Mac's graphics card
# can't run the Vulkan/Metal mode Godot uses by default, which makes it crash).
cd "$(dirname "$0")"
GODOT="$HOME/Desktop/Godot.app/Contents/MacOS/Godot"
if [ ! -x "$GODOT" ]; then
  echo "Couldn't find Godot at $GODOT"
  echo "Edit the GODOT line in open-godot.command to point at your Godot app."
  read -p "Press Enter to close"
  exit 1
fi
exec "$GODOT" --rendering-driver opengl3 --rendering-method gl_compatibility --editor --path godot
