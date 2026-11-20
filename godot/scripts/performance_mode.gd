extends RefCounted
# Performance mode (switched on in the pause menu, off by default, remembered in the save).
# It trades a little picture quality for speed on older laptops:
#   - the 3D world is drawn at 75% of the screen's size (a slightly softer picture; the
#     menus, hotbar and text stay sharp)
#   - the sun's shadows are drawn a little smaller and with a lighter edge filter
# Switching it off puts every setting back exactly as the project has it.

const SAVE_KEY := "performance_mode"
const RENDER_SCALE := 0.75
const SHADOW_SIZE := 2048


static func is_saved_on(wallet: Node) -> bool:
	return bool(wallet.get_value(SAVE_KEY, false))


static func apply(viewport: Viewport, enabled: bool) -> void:
	if enabled:
		viewport.scaling_3d_scale = RENDER_SCALE
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE, false)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	else:
		viewport.scaling_3d_scale = 1.0
		# The project's own settings (what the game uses normally).
		RenderingServer.directional_shadow_atlas_set_size(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)), bool(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits", true)))
		RenderingServer.directional_soft_shadow_filter_set_quality(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)))
