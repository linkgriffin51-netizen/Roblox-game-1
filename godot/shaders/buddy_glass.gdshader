shader_type spatial;
// The buddy's glossy blue glass-candy look (like the old messenger icon): bright cyan
// in the middle, deep blue at the edges, a soft inner glow, light pooling at the bottom,
// and a sharp shine.
render_mode specular_schlick_ggx;

uniform vec4 core_color : source_color = vec4(0.12, 0.6, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.0, 0.04, 0.5, 1.0);
uniform float glow = 0.85;
// At night his glass glows less (day_night.gd sets night_amount: 0 = day, 1 = night). The shop
// previews turn this off (night_response = 0) so they stay bright.
global uniform float night_amount;
uniform float night_response = 1.0;

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 1.1);
	vec3 col = mix(core_color.rgb, edge_color.rgb, rim);
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float bottom = smoothstep(0.1, -0.9, world_normal.y);
	ALBEDO = col * 0.12;
	float dim = mix(1.0, 0.4, night_amount * night_response);
	EMISSION = (col * glow * (0.35 + 0.65 * ndv * ndv) + core_color.rgb * bottom * 0.4) * dim;
	ROUGHNESS = 0.07;
	SPECULAR = 0.35;
	METALLIC = 0.0;
}
