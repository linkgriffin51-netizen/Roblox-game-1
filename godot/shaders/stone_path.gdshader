// The stone path: bubbly, rounded grey stones made in the shader (no texture files).
// UV.x = studs across the path (0 = the middle), UV.y = studs along it. A Voronoi pattern
// places one stone per cell; each is a rounded pebble (its corners are softened and it is
// domed like a bubble, lit with a glossy highlight), in its own shade of grey with a fine
// grain, sitting in thin dark grey gaps, with soft green moss patches in the gaps and over
// the stones' rims. Stones whose middle is near the edge are left out, so the
// edge is ragged instead of a straight strip.
shader_type spatial;
render_mode cull_disabled;

uniform float stone_size = 0.95;           // studs per stone
uniform float path_length = 1000.0;        // stones past the end are left out (set by stone_path.gd)
uniform float path_half = 2.3;             // stones whose centre is further out than this are left out
uniform vec3 stone_light : source_color = vec3(0.36, 0.365, 0.375);
uniform vec3 stone_dark : source_color = vec3(0.22, 0.225, 0.235);
uniform vec3 mortar : source_color = vec3(0.12, 0.125, 0.13);
uniform float roundness = 0.22;           // how much the stones' corners are rounded off (cell units)
uniform float bump = 1.0;
uniform vec3 moss_dark : source_color = vec3(0.17, 0.33, 0.07);
uniform vec3 moss_light : source_color = vec3(0.36, 0.56, 0.13);
uniform float mossiness = 0.4;             // 0 = no moss .. 1 = moss everywhere

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1, 0)), f.x), mix(hash1(i + vec2(0, 1)), hash1(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV / stone_size;
	vec2 cell = floor(p);
	vec2 best_cell = vec2(0.0);
	vec2 best_point = vec2(0.0);
	float f1 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 point = c + 0.15 + 0.7 * hash2(c);
			float d = length(point - p);
			if (d < f1) {
				f1 = d;
				best_cell = c;
				best_point = point;
			}
		}
	}
	// Distance to this stone's border, as a SMOOTH minimum over its cell's edges, so the
	// corners come out rounded instead of sharp (a pebble, not a tile).
	float k = roundness * 0.35;
	float sum = 0.0;
	float soft_sum = 0.0;                                // (a much softer one shapes the dome)
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			if (c == best_cell) {
				continue;
			}
			vec2 point = c + 0.15 + 0.7 * hash2(c);
			vec2 dir = normalize(point - best_point);
			float d = dot(0.5 * (best_point + point) - p, dir);
			sum += exp(-d / k);
			soft_sum += exp(-d / 0.14);
		}
	}
	float edge = -k * log(sum);
	float soft_edge = -0.14 * log(soft_sum);
	// Ragged edge: drop stones whose centre is outside the path (a little random per stone).
	if (abs(best_point.x * stone_size) > path_half + (hash1(best_cell + 7.0) - 0.5) * 0.5) {
		discard;
	}
	// ...and the last stones peter out raggedly where the path reaches the hot spring.
	if (best_point.y * stone_size > path_length - 0.4 - hash1(best_cell + 3.0) * 2.0 * (abs(best_point.x * stone_size) / path_half)) {
		discard;
	}
	float rounded = edge - 0.022;                        // (0.022 = half the gap between stones)
	float inside = smoothstep(0.0, 0.015, rounded);      // 0 = gap, 1 = stone
	// Dome: rises like a bubble from the stone's rim to its middle.
	// (how far out from the stone's middle toward its rim, 0..1: round like a pillow, no ridges)
	float out_t = clamp(f1 / max(f1 + max(soft_edge + 0.1, 0.0), 0.001), 0.0, 1.0);
	float dome = sqrt(max(1.0 - out_t * out_t, 0.0)) * smoothstep(0.0, 0.06, rounded);
	float shade = hash1(best_cell);
	vec3 color = mix(stone_dark, stone_light, shade);
	float grain = value_noise(UV * 9.0) * 0.6 + value_noise(UV * 23.0) * 0.4;
	color *= 0.88 + 0.2 * grain;
	color *= 0.85 + 0.15 * dome;                         // a touch darker round the rim
	color = mix(mortar, color, inside);
	// Moss: soft green patches along the path. In a mossy patch it fills the gaps and creeps
	// up over the rims of the stones (more round the low edges than on the tops), with a fuzzy,
	// speckled edge.
	float patches = value_noise(UV * 0.45 + 3.1) * 0.6 + value_noise(UV * 1.3 + 9.7) * 0.4;
	float fuzz = value_noise(UV * 14.0) * 0.55 + value_noise(UV * 31.0) * 0.45;
	float wet = patches + (mossiness - 0.5) * 0.6;
	float moss_gap = (1.0 - inside) * smoothstep(0.38, 0.5, wet + (fuzz - 0.5) * 0.2);
	float moss_rim = inside * smoothstep(0.66, 0.74, wet + (1.0 - dome) * 0.22 + (fuzz - 0.5) * 0.2);
	float moss = max(moss_gap, moss_rim);
	vec3 moss_color = mix(moss_dark, moss_light, fuzz * 0.8 + patches * 0.2);
	color = mix(color, moss_color, moss);
	// Far away the stones are smaller than a pixel: fade to their average grey (no sparkle).
	float far = smoothstep(0.25, 0.6, length(fwidth(p)));
	vec3 far_color = mix((stone_light + stone_dark) * 0.42, (moss_dark + moss_light) * 0.5, smoothstep(0.45, 0.75, wet) * 0.35);
	color = mix(color, far_color, far);
	ALBEDO = color;
	ROUGHNESS = mix(mix(0.9, 0.42, inside * (1.0 - far)), 1.0, moss);   // glossy, bubbly stones; soft moss
	SPECULAR = mix(mix(0.15, 0.32, inside), 0.08, moss);

	float height = (dome * 0.16 * inside + grain * 0.003 + moss * (0.03 + fuzz * 0.012)) * (1.0 - far);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(height);
	float dhy = dFdy(height);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * bump * 10.0);
}
