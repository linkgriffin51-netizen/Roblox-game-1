shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_back, specular_schlick_ggx;

#include "res://shaders/orb_glass.gdshaderinc"

void fragment() {
	vec3 a;
	float al;
	vec3 e;
	glass(NORMAL, VIEW, false, a, al, e);
	ALBEDO = a;
	ALPHA = al;
	EMISSION = e;
	ROUGHNESS = 0.03;
	SPECULAR = 1.0;
	METALLIC = 0.0;
}
