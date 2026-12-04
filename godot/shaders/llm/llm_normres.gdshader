shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// x = x + norm(y) * weight (Gemma's norm after attention and after the feed-forward).
uniform int in_row = 0;
uniform int res_row = 0;
uniform int n = 640;
uniform int w_off = 0;

void fragment() {
	int i = int(FRAGCOORD.x);
	float ss = 0.0;
	for (int k = 0; k < n; k++) {
		float v = sget(k, in_row);
		ss += v * v;
	}
	float y = sget(i, in_row) * inversesqrt(ss / float(n) + 1e-6) * f32at(uint(w_off + 4 * i));
	COLOR = pack_f(sget(i, res_row) + y);
}
