shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// x = x + W . input (attention output projection, feed-forward down projection).
uniform int in_row = 0;
uniform int n_in = 896;
uniform int res_row = 0;
uniform int type = 6;
uniform int w_off = 0;

void fragment() {
	int i = int(FRAGCOORD.x);
	COLOR = pack_f(sget(i, res_row) + dot_row(type, uint(w_off) + uint(i) * row_bytes(type, n_in), n_in, in_row));
}
