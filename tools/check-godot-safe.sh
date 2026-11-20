#!/bin/bash
# Run before every push. Fails if anything could make Godot crash on the user's Mac
# (old Intel Iris GPU: GPU texture compression / Vulkan paths abort the editor).
cd "$(dirname "$0")/.."
fail=0

# 1. Textures must import lossless by default.
if ! grep -q '"compress/mode": 0' godot/project.godot || ! grep -q '"detect_3d/compress_to": 0' godot/project.godot; then
  echo "FAIL: godot/project.godot is missing the lossless [importer_defaults] texture setting"
  fail=1
fi

# 2. No committed .import file may use compressed textures.
for f in $(git ls-files 'godot/**/*.import' 2>/dev/null); do
  if grep -q '^compress/mode=[1-9]' "$f"; then
    echo "FAIL: $f uses VRAM/Basis compression"
    fail=1
  fi
done

# 3. The renderer must stay OpenGL compatibility.
if ! grep -q 'renderer/rendering_method="gl_compatibility"' godot/project.godot; then
  echo "FAIL: renderer is not gl_compatibility"
  fail=1
fi

# 4. Scripts must not ask for a local RenderingDevice or compute shaders (Vulkan/Metal).
if grep -rEn 'create_local_rendering_device|RenderingDevice|\.glsl|\bcompute\b|shader_type compute' godot/scripts godot/shaders 2>/dev/null | grep -v '^Binary'; then
  echo "FAIL: found GPU compute / RenderingDevice use (crashes on the user's Mac)"
  fail=1
fi

# 5. No image files in the project, and no .glb with embedded images (Godot turns those into
#    texture imports, which is what crashed the user's editor). Ask the user before adding any.
imgs=$(find godot -path godot/.godot -prune -o -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.tga' -o -iname '*.bmp' -o -iname '*.exr' -o -iname '*.hdr' -o -iname '*.svg' \) -print)
# Approved by the user: the painted sky panorama (JPEG, imported lossless).
imgs=$(echo "$imgs" | grep -v '^godot/assets/sky/sky_panorama.jpg$')
# Approved by the user: the night sky panorama (built from the user's painted night sky).
imgs=$(echo "$imgs" | grep -v '^godot/assets/sky/sky_panorama_night.jpg$')
# Approved by the user: the main-menu desktop picture, cut into a background plate, a
# foreground (hills and water) and drifting cloud sprites (assets/source/menu_bg/).
imgs=$(echo "$imgs" | grep -v -E '^godot/assets/menu/(plate\.jpg|foreground\.png|cloud_[0-9]+\.png)$')
if [ -n "$imgs" ]; then
  echo "FAIL: image files in godot/ (ask the user, and make sure they import lossless):"; echo "$imgs"
  fail=1
fi
for g in $(find godot -path godot/.godot -prune -o -type f -iname '*.glb' -print); do
  if grep -aq '"images"' "$g"; then
    echo "FAIL: $g has embedded textures"
    fail=1
  fi
done

[ $fail -eq 0 ] && echo "OK: Godot safety checks passed"
exit $fail
