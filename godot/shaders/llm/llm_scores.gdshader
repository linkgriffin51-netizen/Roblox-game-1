shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
#include "res://shaders/llm/llm_kv.gdshaderinc"
// Attention scores: pixel (p, head) = q_head . k_p / 8.
uniform int q_row = 0;
uniform int sc_row = 0;

void fragment() {
	int p = int(FRAGCOORD.x);
	int h = int(FRAGCOORD.y) - sc_row;
	int kb = (h / 7) * 64;
	float s = 0.0;
	for (int d = 0; d < 64; d++) {
		s += sget(h * 64 + d, q_row) * kval(p, kb + d);
	}
	COLOR = pack_f(s * 0.125);
}
