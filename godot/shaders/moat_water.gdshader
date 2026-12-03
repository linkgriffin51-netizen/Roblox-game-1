shader_type spatial;
// The moat's water (ported from the Roblox water engine's lake surface):
//  - layered Gerstner waves (a long swell plus shorter waves at other angles),
//  - ripples from the simulation on the CPU (passed in as a height texture),
//  - calm, pale water near the banks and deep blue in the middle,
//  - white foam on crests, in ripples and in a soft line along the shore,
//  - clearer looking straight down, more mirror-like at a low angle.
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform sampler2D ripple_map : filter_linear, repeat_disable;
uniform float sim_origin = -43.0;    // world x/z of the map's first texel
uniform float sim_cell = 1.25;       // studs per texel
uniform float sim_count = 70.0;      // texels across

uniform vec4 shallow_color : source_color = vec4(0.48, 0.86, 0.9, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.36, 0.62, 1.0);
uniform float wave_height = 0.22;
uniform float wave_length = 9.0;
uniform float wave_speed = 1.0;
uniform float choppiness = 0.5;

// The moat's shape (must match moat_shape.gd).
uniform float center = 35.0;
uniform float squareness = 4.0;
uniform float water_edge = 5.34;
uniform float bank_top = 5.8;
uniform float bank_foot = 4.0;
uniform float ground = -0.35;
uniform float bed = -4.35;
uniform float water_y = -1.0;

varying float v_fade;
varying float v_ripple;
varying float v_height;
varying float v_depth;

float moat_distance(vec2 p) {
	float r = pow(pow(abs(p.x), squareness) + pow(abs(p.y), squareness), 1.0 / squareness);
	return abs(r - center);
}

float ripple_at(vec2 p) {
	vec2 uv = (p - vec2(sim_origin)) / (sim_cell * sim_count) + vec2(0.5 / sim_count);
	return textureLod(ripple_map, uv, 0.0).r;
}

void vertex() {
	vec2 p0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float d = moat_distance(p0);
	float fade = smoothstep(water_edge, water_edge - 1.2, d);   // calm near the banks
	float bed_here = ground + (bed - ground) * smoothstep(bank_top, bank_foot, d);
	v_depth = water_y - bed_here;

	float t = TIME * wave_speed;
	vec3 offset = vec3(0.0);
	vec3 nsum = vec3(0.0);
	// angle, relative length, share of the height
	vec3 shapes[4] = vec3[](vec3(0.35, 1.0, 0.5), vec3(1.9, 0.61, 0.24), vec3(3.7, 0.4, 0.16), vec3(5.1, 0.26, 0.1));
	for (int i = 0; i < 4; i++) {
		vec2 dir = vec2(cos(shapes[i].x), sin(shapes[i].x));
		float k = 6.28318 / (wave_length * shapes[i].y);
		float amp = wave_height * shapes[i].z;
		float omega = sqrt(35.0 * k);
		float q = amp > 0.0 ? choppiness / (k * amp * 4.0) : 0.0;
		float theta = k * dot(dir, p0) - omega * t;
		float c = cos(theta);
		float s = sin(theta);
		offset.xz += q * amp * fade * dir * c;
		offset.y += amp * s;
		float wa = k * amp;
		nsum.xz += dir * wa * c;
		nsum.y += q * wa * s;
	}
	offset.y *= fade;
	float ripple = ripple_at(p0);
	float e = sim_cell;
	float sx = (ripple_at(p0 + vec2(e, 0.0)) - ripple_at(p0 - vec2(e, 0.0))) / (2.0 * e);
	float sz = (ripple_at(p0 + vec2(0.0, e)) - ripple_at(p0 - vec2(0.0, e))) / (2.0 * e);
	VERTEX += offset + vec3(0.0, ripple, 0.0);
	NORMAL = normalize(vec3(-nsum.x * fade - sx, 1.0 - nsum.y * fade, -nsum.z * fade - sz));
	v_fade = fade;
	v_ripple = ripple;
	v_height = offset.y + ripple;
}

void fragment() {
	float deep = smoothstep(0.2, 3.0, v_depth);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, deep);
	float crest = wave_height * 0.45;
	float foam = max(v_height - crest, 0.0) / (crest + 0.01);
	foam += abs(v_ripple) * 1.5;
	foam += max(0.35 - v_fade, 0.0) * 1.4;   // soft foam along the shore
	col = mix(col, vec3(0.95, 0.98, 1.0), clamp(foam, 0.0, 0.85));
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 4.0);
	ALBEDO = col;
	ALPHA = clamp(mix(0.55, 0.95, fresnel) + deep * 0.15 + foam * 0.3, 0.0, 0.97);
	ROUGHNESS = 0.05;
	SPECULAR = 0.65;
	METALLIC = 0.0;
	EMISSION = col * 0.08;
}
