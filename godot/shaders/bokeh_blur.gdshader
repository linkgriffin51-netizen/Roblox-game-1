shader_type canvas_item;
// Blurs whatever is behind it into soft bokeh: bright spots swell into glowing
// discs. `amount` goes from 0 (sharp) to 1 (fully blurred).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(0.55, 0.75, 1.0, 1.0);

void fragment() {
	float radius = amount * 34.0;
	vec3 sum = vec3(0.0);
	float weights = 0.0;
	for (int i = 0; i < 48; i++) {
		float fi = float(i);
		float r = sqrt((fi + 0.5) / 48.0);
		float a = fi * 2.39996323;
		vec2 offset = vec2(cos(a), sin(a)) * r * radius * SCREEN_PIXEL_SIZE;
		vec3 c = textureLod(screen_texture, SCREEN_UV + offset, amount * 2.0).rgb;
		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		float w = 1.0 + pow(lum, 5.0) * 12.0; // bright spots weigh more: bokeh balls
		sum += c * w;
		weights += w;
	}
	vec3 col = sum / weights;
	col = mix(col, col * tint.rgb * 1.15, amount * 0.35);
	col = mix(col, vec3(0.78, 0.9, 1.0), amount * 0.12);
	COLOR = vec4(col, 1.0);
}
