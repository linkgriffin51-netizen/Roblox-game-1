shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// Feed-forward hidden: gelu(gate . x) * (up . x), 2048 long, laid out from out_row.
uniform int in_row = 0;
uniform int out_row = 0;
uniform int type = 6;
uniform int g_off = 0;
uniform int u_off = 0;

void fragment() {
	int i = lindex(FRAGCOORD.xy, out_row);
	uint rb = row_bytes(type, 640);
	float g = dot_row(type, uint(g_off) + uint(i) * rb, 640, in_row);
	float u = dot_row(type, uint(u_off) + uint(i) * rb, 640, in_row);
	float t = tanh(clamp(0.7978846 * (g + 0.044715 * g * g * g), -20.0, 20.0));
	COLOR = pack_f(0.5 * g * (1.0 + t) * u);
}
