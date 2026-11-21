shader_type spatial;
// The gravity gun's orb: a see-through blue glass bubble. A dent can be pushed into it
// from one side (dent_dir, in the orb's own space; dent_amount 0..1 is how deep): the
// bubble caves in where a package is pressing on it.
render_mode blend_mix, cull_back, depth_draw_never, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(0.25, 0.6, 1.0, 1.0);
uniform vec3 dent_dir = vec3(0.0, 0.0, 1.0);
uniform float dent_amount : hint_range(0.0, 1.0) = 0.0;
uniform float dent_width : hint_range(0.1, 1.2) = 0.95;   // radians-ish: how wide the dent is
uniform float glow = 1.0;

vec3 dent(vec3 p) {
	vec3 n = normalize(p);
	float d = dot(n, normalize(dent_dir));
	float w = smoothstep(cos(dent_width), 1.0, d);
	return p - n * w * w * (3.0 - 2.0 * w) * dent_amount * 0.55;
}

void vertex() {
	vec3 p = VERTEX;
	vec3 n = normalize(p);
	vec3 t1 = normalize(cross(n, abs(n.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 t2 = cross(n, t1);
	float e = 0.02;
	vec3 a = dent(p);
	vec3 b = dent(normalize(p + t1 * e) * length(p));
	vec3 c = dent(normalize(p + t2 * e) * length(p));
	vec3 nn = normalize(cross(b - a, c - a));
	if (dot(nn, n) < 0.0) nn = -nn;
	VERTEX = a;
	NORMAL = nn;
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.2);
	vec3 col = tint.rgb;
	ALBEDO = col * 0.55;
	EMISSION = col * (0.3 + 0.9 * rim) * glow;
	ALPHA = clamp(0.2 + 0.6 * rim + 0.12 * abs(dent_amount), 0.0, 0.9);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
}
