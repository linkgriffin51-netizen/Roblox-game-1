shader_type spatial;
// The house's glass: almost clear face-on, brighter and faintly rainbow at grazing
// angles, with a crisp shine. Drawn from both sides.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float base_alpha = 0.08;
uniform float edge_alpha = 0.5;
uniform float iridescence = 0.3;

void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float f = pow(1.0 - ndv, 3.0);
	vec3 film = 0.5 + 0.5 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + f * 1.3 + 0.15));
	ALBEDO = mix(tint.rgb, film, iridescence * f);
	ALPHA = mix(base_alpha, edge_alpha, f);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	METALLIC = 0.0;
	EMISSION = tint.rgb * f * 0.12;
}
