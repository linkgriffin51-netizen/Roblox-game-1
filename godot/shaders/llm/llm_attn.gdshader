shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
#include "res://shaders/llm/llm_kv.gdshaderinc"
// Softmax of the scores (positions p_start..npos-1: the near layers only look back 512 words),
// weighted sum of the remembered values.
uniform int sc_row = 0;
uniform int npos = 1;
uniform int p_start = 0;

void fragment() {
	int i = int(FRAGCOORD.x);
	int h = i / 256;
	int vc = 256 + (i & 255);
	float m = -1e30;
	for (int p = p_start; p < npos; p++) {
		m = max(m, sget(p, sc_row + h));
	}
	float sum = 0.0;
	float acc = 0.0;
	for (int p = p_start; p < npos; p++) {
		float e = exp(sget(p, sc_row + h) - m);
		sum += e;
		acc += e * kval(p, vc);
	}
	COLOR = pack_f(acc / sum);
}
