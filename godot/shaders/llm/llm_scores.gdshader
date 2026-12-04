shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
#include "res://shaders/llm/llm_kv.gdshaderinc"
// Attention scores: pixel (p, head) = q_head . k_p / 16 (all 4 heads share one key/value head).
uniform int q_row = 0;
uniform int sc_row = 0;

void fragment() {
	int p = int(FRAGCOORD.x);
	int h = int(FRAGCOORD.y) - sc_row;
	float s = 0.0;
	for (int d = 0; d < 256; d++) {
		s += sget(h * 256 + d, q_row) * kval(p, d);
	}
	COLOR = pack_f(s * 0.0625);
}
