shader_type spatial;
// The computer's screen: a glowing Frutiger Aero desktop drawn by maths (no image):
// a blue sky with a soft sun, rolling green hills, bubbles drifting up, a glass window
// with a title bar, and a glossy taskbar with a green start orb. A faint CRT shimmer on top.
render_mode unshaded, cull_disabled;

uniform float brightness = 1.15;

float circle(vec2 p, vec2 c, float r, float soft) {
	return 1.0 - smoothstep(r - soft, r + soft, length(p - c));
}

float box(vec2 p, vec2 lo, vec2 hi, float r) {
	vec2 c = (lo + hi) * 0.5;
	vec2 h = (hi - lo) * 0.5 - vec2(r);
	vec2 q = abs(p - c) - h;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	return 1.0 - smoothstep(-0.004, 0.004, d);
}

void fragment() {
	vec2 uv = UV;
	uv.y = 1.0 - uv.y;               // 0 = top of the screen
	float aspect = 1.95 / 1.55;
	vec2 p = vec2(uv.x * aspect, uv.y);

	// Sky.
	vec3 col = mix(vec3(0.12, 0.45, 0.92), vec3(0.62, 0.86, 1.0), smoothstep(0.0, 0.75, uv.y));
	col += vec3(1.0, 0.98, 0.85) * circle(p, vec2(0.25, 0.18), 0.05, 0.08) * 0.8;
	// Hills.
	float hill1 = 0.68 + 0.06 * sin(uv.x * 5.0 + 1.0);
	float hill2 = 0.76 + 0.05 * sin(uv.x * 7.0 + 3.0);
	col = mix(col, vec3(0.35, 0.78, 0.25), smoothstep(hill1, hill1 + 0.005, uv.y));
	col = mix(col, vec3(0.22, 0.62, 0.16), smoothstep(hill2, hill2 + 0.005, uv.y));
	// Bubbles drifting up.
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		vec2 c = vec2(fract(fi * 0.37 + 0.1) * aspect, 1.0 - fract(TIME * (0.03 + fi * 0.006) + fi * 0.29));
		float r = 0.025 + fract(fi * 0.53) * 0.035;
		float ring = circle(p, c, r, 0.004) - circle(p, c, r * 0.8, 0.01);
		col = mix(col, vec3(0.9, 0.97, 1.0), ring * 0.7);
		col += vec3(1.0) * circle(p, c + vec2(-r * 0.35, -r * 0.35), r * 0.22, 0.006) * 0.6;
	}
	// A glass window.
	float win = box(p, vec2(0.62, 0.2), vec2(1.12, 0.6), 0.02);
	col = mix(col, mix(vec3(0.85, 0.93, 1.0), vec3(0.97, 0.99, 1.0), uv.y), win * 0.85);
	float bar = box(p, vec2(0.62, 0.2), vec2(1.12, 0.26), 0.02);
	col = mix(col, mix(vec3(0.4, 0.75, 1.0), vec3(0.15, 0.5, 0.95), smoothstep(0.2, 0.26, uv.y)), bar);
	col = mix(col, vec3(1.0, 0.45, 0.4), circle(p, vec2(1.09, 0.23), 0.012, 0.003));
	// Taskbar and start orb.
	float task = smoothstep(0.905, 0.91, uv.y);
	col = mix(col, mix(vec3(0.45, 0.78, 1.0), vec3(0.08, 0.4, 0.85), smoothstep(0.91, 1.0, uv.y)), task);
	col = mix(col, vec3(0.3, 0.85, 0.35), circle(p, vec2(0.06, 0.955), 0.032, 0.004));
	col += vec3(1.0) * circle(p, vec2(0.05, 0.945), 0.012, 0.006) * 0.5;
	// CRT shimmer and a soft glare.
	col *= 0.94 + 0.06 * sin(uv.y * 420.0 + TIME * 6.0);
	col += vec3(1.0) * smoothstep(0.35, 0.0, length(uv - vec2(0.2, 0.15))) * 0.12;
	ALBEDO = col * brightness;
}
