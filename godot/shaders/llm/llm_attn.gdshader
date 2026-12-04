shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
#include "res://shaders/llm/llm_kv.gdshaderinc"
// Softmax of the scores, weighted sum of the remembered values.
uniform int sc_row = 0;
uniform int npos = 1;

void fragment() {
	int i = int(FRAGCOORD.x);
	int h = i / 64;
	int vc = 128 + (h / 7) * 64 + (i & 63);
	float m = -1e30;
	for (int p = 0; p < npos; p++) {
		m = max(m, sget(p, sc_row + h));
	}
	float sum = 0.0;
	float acc = 0.0;
	for (int p = 0; p < npos; p++) {
		float e = exp(sget(p, sc_row + h) - m);
		sum += e;
		acc += e * kval(p, vc);
	}
	COLOR = pack_f(acc / sum);
}
