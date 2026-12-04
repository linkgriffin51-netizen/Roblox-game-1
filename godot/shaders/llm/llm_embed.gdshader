shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// The word's row of the embedding table (Q8_0, 640 numbers = 680 bytes) x sqrt(640) -> the residual stream.
uniform int row_in_chunk = 0;
uniform float scale = 25.298221;

void fragment() {
	int i = int(FRAGCOORD.x);
	uint a = uint(row_in_chunk) * 680u + uint(i / 32) * 34u;
	float d = f16(rd32(a));
	int v = int(byte_of(rd32(a + 2u + uint(i % 32)), 0));
	v -= (v & 128) << 1;
	COLOR = pack_f(d * float(v) * scale);
}
