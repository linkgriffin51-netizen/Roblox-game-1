// One soft wisp of steam (or a piece of the cloud above the hot spring): a quad that always
// faces the camera (or only turns round its upright axis, for the flat cloud), drawn as a
// soft blob broken up by slowly drifting noise, so it reads as a thin curling wisp.
// Used by a MultiMesh: each instance's COLOR.a is its strength, INSTANCE_CUSTOM.x a seed.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float night_amount;
uniform bool upright_only = false;     // turn only round Y (keeps the cloud flat and wide)
uniform float wispiness = 0.55;        // higher = thinner, stringier
uniform float drift = 0.25;            // how fast the noise inside drifts
uniform vec3 tint : source_color = vec3(0.96, 0.99, 1.0);

varying float seed;
varying float strength;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	strength = COLOR.a;
	mat4 facing;
	if (upright_only) {
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
		vec3 front = normalize(cross(side, vec3(0.0, 1.0, 0.0)));
		facing = mat4(vec4(side, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(front, 0.0), MODEL_MATRIX[3]);
	} else {
		facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * facing * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += noise(p) * a;
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float blob = 1.0 - smoothstep(0.15, 1.0, length(uv));
	vec2 q = uv * vec2(1.3, 0.9) + vec2(seed * 7.31, seed * 3.17 - TIME * drift);
	// a little curl: the noise is pushed around by another noise
	q += vec2(fbm(q * 0.8 + 4.0), fbm(q * 0.8 - 2.0)) * 0.9;
	float n = fbm(q * 1.6);
	float wisp = smoothstep(wispiness - 0.15, wispiness + 0.25, n);
	ALBEDO = tint * mix(1.0, 0.45, night_amount);
	ALPHA = clamp(blob * wisp * strength, 0.0, 1.0);
}
