shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// One logit per word: its embedding row (tied output, Q8_0) . normed x. wt = this chunk of the table.
uniform int in_row = 0;
uniform int out_row = 0;
uniform int chunk_start = 0;

void fragment() {
	int i = lindex(FRAGCOORD.xy, out_row);
	COLOR = pack_f(dot_q8_0(uint(i - chunk_start) * 680u, 20, in_row));
}
