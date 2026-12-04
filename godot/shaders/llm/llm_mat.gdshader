shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// out[i] = weight row i . input (n_in long, from in_row). Pixel x0 + i of the drawn row.
uniform int in_row = 0;
uniform int n_in = 640;
uniform int x0 = 0;
uniform int type = 6;
uniform int w_off = 0;

void fragment() {
	int i = int(FRAGCOORD.x) - x0;
	COLOR = pack_f(dot_row(type, uint(w_off) + uint(i) * row_bytes(type, n_in), n_in, in_row));
}
