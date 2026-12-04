shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// Feed-forward hidden: silu(gate . x) * (up . x), 4864 long, laid out from out_row.
uniform int in_row = 0;
uniform int out_row = 0;
uniform int type = 6;
uniform int g_off = 0;
uniform int u_off = 0;

void fragment() {
	int i = lindex(FRAGCOORD.xy, out_row);
	uint rb = row_bytes(type, 896);
	float g = dot_row(type, uint(g_off) + uint(i) * rb, 896, in_row);
	float u = dot_row(type, uint(u_off) + uint(i) * rb, 896, in_row);
	COLOR = pack_f(g / (1.0 + exp(-g)) * u);
}
