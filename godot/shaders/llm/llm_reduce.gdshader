shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "res://shaders/llm/llm_common.gdshaderinc"
// Picking the next word in a few shrinking passes.
// mode 0: max of (penalised) logits per group; 1: max of values; 2: sample = best of
// logit/temp + Gumbel noise among words within min-p of the best; 3: best of (value, index) pairs.
uniform int mode = 0;
uniform int in_row = 0;
uniform int n_in = 0;
uniform int group = 64;
uniform int out_row = 0;
uniform int out_idx_row = -1;     // (modes 2, 3: where the word numbers go)
uniform int in_idx_row = 0;
uniform int logit_row = 0;
uniform int max_x = 0;
uniform int max_y = 0;
uniform float temp = 0.7;
uniform float minp_log = -3.0;
uniform int seed = 1;
uniform int recent[64];
uniform int n_recent = 0;
uniform float penalty = 1.1;
uniform int stop_a = 1;           // the end words may be picked (they end the answer)...
uniform int stop_b = 106;
uniform ivec2 ok_a = ivec2(107, 167);      // ...and these ranges of ordinary words; the rest
uniform ivec2 ok_b = ivec2(238, 255967);   // (control words, html tags, image words) never
uniform bool stamp = false;
uniform int step = 0;

uint hash_u(uint x) {
	x ^= x >> 16u;
	x *= 2146121005u;
	x ^= x >> 15u;
	x *= 2221713035u;
	x ^= x >> 16u;
	return x;
}

float adj(int i) {
	bool ok = i == stop_a || i == stop_b || (i >= ok_a.x && i <= ok_a.y) || (i >= ok_b.x && i <= ok_b.y);
	if (!ok) {
		return -1e30;
	}
	float l = lget(logit_row, i);
	for (int k = 0; k < n_recent; k++) {
		if (recent[k] == i) {
			return l > 0.0 ? l / penalty : l * penalty;
		}
	}
	return l;
}

void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy);
	bool index_row = out_idx_row >= 0 && p.y >= out_idx_row;
	int k = lindex(FRAGCOORD.xy, index_row ? out_idx_row : out_row);
	if (stamp && index_row && k > 0) {
		COLOR = pack_f(k == 1 ? float(step) : 12345.0);
	} else if (mode == 0 || mode == 1) {
		float best = -1e30;
		for (int j = 0; j < group; j++) {
			int i = k * group + j;
			if (i < n_in) {
				best = max(best, mode == 0 ? adj(i) : lget(in_row, i));
			}
		}
		COLOR = pack_f(best);
	} else {
		float thr = sget(max_x, max_y) + temp * minp_log;
		float best = -3e38;
		float bi = 0.0;
		for (int j = 0; j < group; j++) {
			int i = k * group + j;
			if (i < n_in) {
				float s;
				float idx;
				if (mode == 2) {
					s = adj(i);
					idx = float(i);
					if (s < thr) {
						s = -2e38;
					} else if (temp > 0.0) {
						float u = (float(hash_u(uint(i) ^ hash_u(uint(seed))) >> 8u) + 0.5) / 16777216.0;
						s = s / temp - log(-log(u));
					}
				} else {
					s = lget(in_row, i);
					idx = lget(in_idx_row, i);
				}
				if (s > best) {
					best = s;
					bi = idx;
				}
			}
		}
		COLOR = pack_f(index_row ? bi : best);
	}
}
