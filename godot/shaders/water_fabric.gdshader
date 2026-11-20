shader_type spatial;
// The sofa's water look, painted by maths (no image file, so nothing for Godot to
// compress): glossy blue water with a net of bright caustic lines, soft white cloud
// reflections and little star sparkles. It is a STILL picture (the pattern is frozen at one
// moment, `frozen_time`); it no longer shimmers or twinkles.

uniform vec4 deep_color : source_color = vec4(0.04, 0.20, 0.80, 1.0);
uniform vec4 mid_color : source_color = vec4(0.07, 0.42, 0.95, 1.0);
uniform vec4 light_color : source_color = vec4(0.45, 0.90, 1.0, 1.0);
uniform float tile = 2.1;        // pattern size (bigger = finer)
uniform float shimmer = 0.06;     // (scales the frozen moment into the pattern's position)
uniform float frozen_time = 20.0; // the moment of the water that is shown, held still
uniform float cloud_amount = 0.6;
uniform float sparkle_amount = 0.11;

varying vec3 obj_pos;

void vertex() {
	obj_pos = VERTEX;
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash33(vec3 p) {
	return vec3(hash13(p), hash13(p + 17.1), hash13(p + 41.7));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + 11.7;
		a *= 0.5;
	}
	return v;
}

// Bright thin lines where noise crosses its middle: looks like light caustics.
float caustics(vec3 p, float t) {
	float n1 = fbm(p + vec3(0.0, t, t * 0.6));
	float n2 = fbm(p * 1.7 + vec3(t * 0.8, 3.3, -t));
	float l1 = pow(1.0 - abs(n1 * 2.0 - 1.0), 7.0);
	float l2 = pow(1.0 - abs(n2 * 2.0 - 1.0), 7.0);
	return clamp(l1 + l2 * 0.8, 0.0, 1.0);
}

// Four-pointed twinkles scattered over the surface.
float sparkles(vec3 p, float t) {
	vec3 q = p * 4.0;
	vec3 cell = floor(q);
	vec3 local = fract(q) - 0.5;
	vec3 h = hash33(cell);
	float on = step(1.0 - sparkle_amount, h.x);
	vec3 d = local - (h - 0.5) * 0.4;
	float r = length(d);
	float core = exp(-r * 26.0);
	float cross_shape = max(0.0, 1.0 - abs(d.x) * 22.0) * max(0.0, 1.0 - abs(d.y) * 4.0)
		+ max(0.0, 1.0 - abs(d.y) * 22.0) * max(0.0, 1.0 - abs(d.x) * 4.0);
	float twinkle = 0.65 + 0.35 * sin(t * 6.0 + h.y * 40.0);
	return on * (core + 0.5 * cross_shape) * twinkle;
}

void fragment() {
	float t = frozen_time * shimmer;
	vec3 p = obj_pos * tile;

	// Depth of colour: darker pools and lighter swells.
	float swell = fbm(p * 0.55 + vec3(2.0, t, 0.0));
	vec3 col = mix(deep_color.rgb, mid_color.rgb, smoothstep(0.25, 0.7, swell));

	// Caustic lines, brighter where the water is lighter.
	float c = caustics(p * 1.1, t);
	col = mix(col, light_color.rgb, c * (0.45 + 0.4 * swell));

	// Soft white clouds reflected in the water.
	float cloud_noise = fbm(p * 0.28 + vec3(5.0, 1.0, t * 0.5));
	float cloud = smoothstep(0.55, 0.78, cloud_noise) * cloud_amount;
	col = mix(col, vec3(0.93, 0.97, 1.0), cloud);

	float spark = sparkles(p, frozen_time) * (1.0 - cloud * 0.5);
	col += vec3(1.0) * spark;

	ALBEDO = col * 0.85;
	EMISSION = col * (0.05 + c * 0.2) + vec3(1.0) * spark * 0.5;
	ROUGHNESS = mix(0.3, 0.5, cloud);
	SPECULAR = 0.45;
	METALLIC = 0.0;
}
