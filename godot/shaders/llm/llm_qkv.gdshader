shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// One of q (part 0), k (1) or v (2): weight row . normed x + bias, then rotary position for q and k.
uniform int part = 0;
uniform int x0 = 0;
uniform int in_row = 0;
uniform int type = 6;
uniform int w_off = 0;
uniform int b_off = 0;
uniform vec2 rope[32];

float proj(int i) {
	return dot_row(type, uint(w_off) + uint(i) * row_bytes(type, 896), 896, in_row) + f32at(uint(b_off + 4 * i));
}

void fragment() {
	int i = int(FRAGCOORD.x) - x0;
	float v = proj(i);
	if (part < 2) {
		int d = i & 63;
		float pv = proj(d < 32 ? i + 32 : i - 32);
		vec2 cs = rope[d & 31];
		v = d < 32 ? v * cs.x - pv * cs.y : v * cs.x + pv * cs.y;
	}
	COLOR = pack_f(v);
}
