shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// Per head of 256: RMS norm x weight (q_norm / k_norm), then the rotary position (neox halves).
uniform int in_row = 0;
uniform int x0 = 0;
uniform int w_off = 0;
uniform vec2 rope[128];

float nv(int h, int d, float inv) {
	return sget(h * 256 + d, in_row) * inv * f32at(uint(w_off + 4 * d));
}

void fragment() {
	int i = int(FRAGCOORD.x) - x0;
	int h = i / 256;
	int d = i & 255;
	float ss = 0.0;
	for (int k = 0; k < 256; k++) {
		float v = sget(h * 256 + k, in_row);
		ss += v * v;
	}
	float inv = inversesqrt(ss / 256.0 + 1e-6);
	vec2 cs = rope[d & 127];
	float v = nv(h, d, inv);
	float o = d < 128 ? v * cs.x - nv(h, d + 128, inv) * cs.y : v * cs.x + nv(h, d - 128, inv) * cs.y;
	COLOR = pack_f(o);
}
