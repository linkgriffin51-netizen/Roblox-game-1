// Shared helpers for the on-phone language model (see scripts/llm/gemma_gpu.gd).
// Every number lives in ONE pixel of an 8-bit RGBA picture: the four bytes of a 32-bit float.
// A pass reads what earlier passes drew from the back buffer (`scr`) and draws its own results.
// Weights are the model file's raw bytes uploaded as RGBA8 textures 4096 texels wide (`wt`).
// The working picture is 1024 wide; long vectors wrap onto the next row.

uniform sampler2D scr : hint_screen_texture, filter_nearest;
uniform sampler2D wt : filter_nearest;

vec4 pack_f(float f) {
	uint u = floatBitsToUint(f);
	return vec4(float(u & 255u), float((u >> 8u) & 255u), float((u >> 16u) & 255u), float(u >> 24u)) / 255.0;
}

float unpack_f(vec4 c) {
	uvec4 b = uvec4(round(c * 255.0));
	return uintBitsToFloat(b.r | (b.g << 8u) | (b.b << 16u) | (b.a << 24u));
}

float sget(int x, int y) {
	return unpack_f(texelFetch(scr, ivec2(x, y), 0));
}

// A long vector laid out row after row, 1024 to a row, starting at `row`.
float lget(int row, int i) {
	return sget(i & 1023, row + (i >> 10));
}

int lindex(vec2 frag, int row) {
	ivec2 p = ivec2(frag);
	return (p.y - row) * 1024 + p.x;
}

// ---- reading the weight bytes ----
uint word(uint wi) {
	uvec4 b = uvec4(round(texelFetch(wt, ivec2(int(wi & 4095u), int(wi >> 12u)), 0) * 255.0));
	return b.r | (b.g << 8u) | (b.b << 16u) | (b.a << 24u);
}

uint rd32(uint a) {
	uint w0 = word(a >> 2u);
	uint sh = (a & 3u) * 8u;
	if (sh == 0u) {
		return w0;
	}
	return (w0 >> sh) | (word((a >> 2u) + 1u) << (32u - sh));
}

// (decoded by hand: GPUs' unpackHalf2x16 can flush the tiny "subnormal" halves to zero, and
// the Q6_K scales in this model are often that small)
float f16(uint h) {
	uint e = (h >> 10u) & 31u;
	uint m = h & 1023u;
	float v;
	if (e == 0u) {
		v = float(m) * 5.9604645e-8;
	} else {
		v = uintBitsToFloat(((e + 112u) << 23u) | (m << 13u));
	}
	return (h & 32768u) != 0u ? -v : v;
}

float f32at(uint a) {
	return uintBitsToFloat(word(a >> 2u));
}

uint byte_of(uint w, int k) {
	return (w >> (uint(k) * 8u)) & 255u;
}

// ---- dot products of one weight row with a vector on the screen ----
// Q8_0: blocks of 32: f16 scale + 32 signed bytes (34 bytes).
float dot_q8_0(uint a0, int nblocks, int in_row) {
	float total = 0.0;
	for (int b = 0; b < nblocks; b++) {
		uint a = a0 + uint(b) * 34u;
		float d = f16(rd32(a));
		float s = 0.0;
		for (int w = 0; w < 8; w++) {
			uint q = rd32(a + 2u + uint(w) * 4u);
			for (int k = 0; k < 4; k++) {
				int v = int(byte_of(q, k));
				v -= (v & 128) << 1;
				s += float(v) * lget(in_row, b * 32 + w * 4 + k);
			}
		}
		total += d * s;
	}
	return total;
}

// Q5_0: blocks of 32: f16 scale, 32 high bits, 16 bytes of low nibbles (22 bytes).
float dot_q5_0(uint a0, int nblocks, int in_row) {
	float total = 0.0;
	for (int b = 0; b < nblocks; b++) {
		uint a = a0 + uint(b) * 22u;
		float d = f16(rd32(a));
		uint qh = rd32(a + 2u);
		uint q[4];
		q[0] = rd32(a + 6u);
		q[1] = rd32(a + 10u);
		q[2] = rd32(a + 14u);
		q[3] = rd32(a + 18u);
		float s = 0.0;
		int xi = b * 32;
		for (int j = 0; j < 16; j++) {
			uint by = byte_of(q[j >> 2], j & 3);
			float lo = float(int((by & 15u) | (((qh >> uint(j)) & 1u) << 4u)) - 16);
			float hi = float(int((by >> 4u) | (((qh >> uint(j + 16)) & 1u) << 4u)) - 16);
			s += lo * lget(in_row, xi + j) + hi * lget(in_row, xi + j + 16);
		}
		total += d * s;
	}
	return total;
}

// Q4_K: super-blocks of 256 (144 bytes): f16 d, f16 dmin, 12 bytes of 6-bit scales/mins, 128 bytes of nibbles.
float dot_q4_k(uint a0, int nsb, int in_row) {
	float total = 0.0;
	for (int sb = 0; sb < nsb; sb++) {
		uint a = a0 + uint(sb) * 144u;
		uint w0 = rd32(a);
		float d = f16(w0);
		float dmin = f16(w0 >> 16u);
		uint sw[3];
		sw[0] = rd32(a + 4u);
		sw[1] = rd32(a + 8u);
		sw[2] = rd32(a + 12u);
		uint sc[12];
		for (int k = 0; k < 12; k++) {
			sc[k] = byte_of(sw[k >> 2], k & 3);
		}
		int base = sb * 256;
		for (int c = 0; c < 4; c++) {
			float scl[2];
			float mn[2];
			for (int h = 0; h < 2; h++) {
				int j = c * 2 + h;
				uint s6;
				uint m6;
				if (j < 4) {
					s6 = sc[j] & 63u;
					m6 = sc[j + 4] & 63u;
				} else {
					s6 = (sc[j + 4] & 15u) | ((sc[j - 4] >> 6u) << 4u);
					m6 = (sc[j + 4] >> 4u) | ((sc[j] >> 6u) << 4u);
				}
				scl[h] = d * float(s6);
				mn[h] = dmin * float(m6);
			}
			float s1 = 0.0;
			float s2 = 0.0;
			float x1 = 0.0;
			float x2 = 0.0;
			for (int w = 0; w < 8; w++) {
				uint q = rd32(a + 16u + uint(c * 32 + w * 4));
				for (int k = 0; k < 4; k++) {
					int l = w * 4 + k;
					uint by = byte_of(q, k);
					float xa = lget(in_row, base + c * 64 + l);
					float xb = lget(in_row, base + c * 64 + 32 + l);
					s1 += float(by & 15u) * xa;
					s2 += float(by >> 4u) * xb;
					x1 += xa;
					x2 += xb;
				}
			}
			total += scl[0] * s1 - mn[0] * x1 + scl[1] * s2 - mn[1] * x2;
		}
	}
	return total;
}

// Q6_K: super-blocks of 256 (210 bytes): 128 bytes low nibbles, 64 bytes high 2-bits, 16 signed scales, f16 d.
float dot_q6_k(uint a0, int nsb, int in_row) {
	float total = 0.0;
	for (int sb = 0; sb < nsb; sb++) {
		uint a = a0 + uint(sb) * 210u;
		float d = f16(rd32(a + 208u));
		for (int n = 0; n < 2; n++) {
			uint qla = a + uint(n * 64);
			uint qha = a + 128u + uint(n * 32);
			float scf[8];
			uint s0 = rd32(a + 192u + uint(n * 8));
			uint s1 = rd32(a + 196u + uint(n * 8));
			for (int k = 0; k < 8; k++) {
				int v = int(byte_of(k < 4 ? s0 : s1, k & 3));
				v -= (v & 128) << 1;
				scf[k] = d * float(v);
			}
			int base = sb * 256 + n * 128;
			float acc[8];
			for (int k = 0; k < 8; k++) {
				acc[k] = 0.0;
			}
			for (int w = 0; w < 8; w++) {
				uint qa = rd32(qla + uint(w * 4));
				uint qb = rd32(qla + 32u + uint(w * 4));
				uint qh = rd32(qha + uint(w * 4));
				for (int k = 0; k < 4; k++) {
					int l = w * 4 + k;
					uint b1 = byte_of(qa, k);
					uint b2 = byte_of(qb, k);
					uint hb = byte_of(qh, k);
					float q1 = float(int((b1 & 15u) | ((hb & 3u) << 4u)) - 32);
					float q2 = float(int((b2 & 15u) | (((hb >> 2u) & 3u) << 4u)) - 32);
					float q3 = float(int((b1 >> 4u) | (((hb >> 4u) & 3u) << 4u)) - 32);
					float q4 = float(int((b2 >> 4u) | (((hb >> 6u) & 3u) << 4u)) - 32);
					int is = l >> 4;
					acc[is] += q1 * lget(in_row, base + l);
					acc[is + 2] += q2 * lget(in_row, base + l + 32);
					acc[is + 4] += q3 * lget(in_row, base + l + 64);
					acc[is + 6] += q4 * lget(in_row, base + l + 96);
				}
			}
			for (int k = 0; k < 8; k++) {
				total += scf[k] * acc[k];
			}
		}
	}
	return total;
}

// Type codes (GGML): 0 F32, 8 Q8_0, 6 Q5_0, 12 Q4_K, 14 Q6_K.
float dot_row(int type, uint a, int n, int in_row) {
	if (type == 6) {
		return dot_q5_0(a, n / 32, in_row);
	} else if (type == 8) {
		return dot_q8_0(a, n / 32, in_row);
	} else if (type == 12) {
		return dot_q4_k(a, n / 256, in_row);
	}
	return dot_q6_k(a, n / 256, in_row);
}

uint row_bytes(int type, int n) {
	if (type == 6) {
		return uint(n / 32 * 22);
	} else if (type == 8) {
		return uint(n / 32 * 34);
	} else if (type == 12) {
		return uint(n / 256 * 144);
	}
	return uint(n / 256 * 210);
}
