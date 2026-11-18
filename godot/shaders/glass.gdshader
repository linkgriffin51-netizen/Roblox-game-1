shader_type canvas_item;
// Liquid glass: a rounded, see-through panel with a bright rim, a glossy top
// shine and light bouncing up inside the bottom (Frutiger Aero).

uniform vec4 top_color : source_color = vec4(0.6, 0.87, 1.0, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.18, 0.63, 0.93, 1.0);
uniform float opacity = 0.6;
uniform float radius = 18.0;
uniform vec2 rect_size = vec2(100.0, 100.0);

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 pixel = UV * rect_size;
	vec2 p = pixel - rect_size * 0.5;
	float r = min(radius, min(rect_size.x, rect_size.y) * 0.5);
	float d = rounded_box(p, rect_size * 0.5, r);
	float inside = 1.0 - smoothstep(-1.0, 0.5, d);

	vec3 col = mix(top_color.rgb, bottom_color.rgb, UV.y);
	// Glossy shine across the top half.
	col += vec3(1.0) * 0.38 * (1.0 - smoothstep(0.0, 0.5, UV.y));
	// Light bouncing up from the bottom.
	col += vec3(1.0) * 0.18 * smoothstep(0.72, 1.0, UV.y);
	// Bright rim, strongest along the top edge.
	float rim = smoothstep(-2.6, -0.8, d) * (1.0 - smoothstep(-0.8, 0.5, d));
	col = mix(col, vec3(1.0), rim * (0.9 - 0.45 * UV.y));

	float a = mix(opacity, 1.0, rim * 0.7);
	COLOR = vec4(col, a * inside);
}
