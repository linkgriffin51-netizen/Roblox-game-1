shader_type spatial;
// The star coins: glossy green glass candy, bright and minty in the middle, deep
// emerald at the edges, glowing softly with a crisp shine (Frutiger Aero).
render_mode specular_schlick_ggx;

uniform vec4 core_color : source_color = vec4(0.3, 1.0, 0.3, 1.0);
uniform vec4 edge_color : source_color = vec4(0.0, 0.36, 0.06, 1.0);
uniform float glow = 1.0;

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 1.2);
	vec3 col = mix(core_color.rgb, edge_color.rgb, rim);
	ALBEDO = col * 0.25;
	EMISSION = col * glow * (0.35 + 0.65 * ndv * ndv);
	ROUGHNESS = 0.06;
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
