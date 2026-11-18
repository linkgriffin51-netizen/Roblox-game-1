shader_type spatial;
// A soft, glossy white speech bubble with a faint aqua edge.
render_mode specular_schlick_ggx;

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.5);
	vec3 col = mix(vec3(1.0), vec3(0.72, 0.9, 1.0), rim);
	ALBEDO = col * 0.85;
	EMISSION = col * 0.62;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
}
