// The hot spring's water: milky warm turquoise, gently stirring (small ripples moving in two
// directions), glossy with a soft fresnel sheen, a faint glow of its own.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

global uniform float night_amount;
uniform vec3 deep : source_color = vec3(0.05, 0.42, 0.47);
uniform vec3 shallow : source_color = vec3(0.30, 0.70, 0.70);
uniform vec3 glow : source_color = vec3(0.20, 0.70, 0.72);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ripples(vec2 p, float t) {
	return sin(p.x * 1.7 + t * 0.8) * sin(p.y * 1.3 - t * 0.6) * 0.5
		+ sin((p.x + p.y) * 2.9 + t * 1.3) * 0.25
		+ sin((p.x - p.y * 0.7) * 4.3 - t * 1.7) * 0.12;
}

void fragment() {
	vec2 p = world.xz;
	float t = TIME;
	float e = 0.05;
	float h = ripples(p, t);
	float dx = (ripples(p + vec2(e, 0.0), t) - h) / e;
	float dz = (ripples(p + vec2(0.0, e), t) - h) / e;
	vec3 n = normalize(vec3(-dx * 0.06, 1.0, -dz * 0.06));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, 0.45 + 0.25 * h + 0.3 * fresnel);
	ROUGHNESS = 0.06;
	SPECULAR = 0.35;
	EMISSION = glow * 0.06 * mix(1.0, 0.6, night_amount);
	ALPHA = mix(0.93, 0.99, fresnel);
}
