shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// RMS norm of a 896 vector times its weight.
uniform int in_row = 0;
uniform int w_off = 0;

void fragment() {
	int i = int(FRAGCOORD.x);
	float ss = 0.0;
	for (int k = 0; k < 896; k++) {
		float v = sget(k, in_row);
		ss += v * v;
	}
	COLOR = pack_f(sget(i, in_row) * inversesqrt(ss / 896.0 + 1e-6) * f32at(uint(w_off + 4 * i)));
}
