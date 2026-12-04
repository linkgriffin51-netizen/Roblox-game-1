shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// RMS norm of an n-long vector times its weight (Gemma's norm weights already include the +1).
uniform int in_row = 0;
uniform int n = 640;
uniform int w_off = 0;

void fragment() {
	int i = int(FRAGCOORD.x);
	float ss = 0.0;
	for (int k = 0; k < n; k++) {
		float v = sget(k, in_row);
		ss += v * v;
	}
	COLOR = pack_f(sget(i, in_row) * inversesqrt(ss / float(n) + 1e-6) * f32at(uint(w_off + 4 * i)));
}
