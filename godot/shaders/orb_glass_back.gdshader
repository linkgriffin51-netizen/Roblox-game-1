shader_type spatial;
// The inside of the glass, drawn first so the front layer sits over it.
render_mode blend_premul_alpha, depth_draw_never, cull_front, specular_schlick_ggx;

#include "res://shaders/orb_glass.gdshaderinc"

void fragment() {
	vec3 a;
	float al;
	vec3 e;
	glass(NORMAL, VIEW, true, a, al, e);
	ALBEDO = a;
	ALPHA = al;
	EMISSION = e;
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
	METALLIC = 0.0;
}
