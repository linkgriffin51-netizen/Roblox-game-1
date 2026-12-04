// The model's memory of earlier words (keys and values per layer), for the attention passes.
// Words read in EARLIER frames are in the KV picture (`kvt`, its own SubViewport: layer L at
// x (L % 12) * 256, y (L / 12) * 1024 + position; keys at +0, values at +128). Words read in
// THIS frame (one per chain) are still in the working picture: chain k's 24 x 256 numbers from
// row new_row + k * 6.

uniform sampler2D kvt : filter_nearest;
uniform bool kv_flip = false;      // (another viewport's picture can come out upside down)
uniform int kv_h = 2048;
uniform int base_pos = 0;          // position of chain 0 in this frame
uniform int new_row = 0;
uniform int layer = 0;
uniform int kx = 0;
uniform int ky0 = 0;

float kval(int p, int c) {
	if (p >= base_pos) {
		return lget(new_row + (p - base_pos) * 6, layer * 256 + c);
	}
	int y = ky0 + p;
	if (kv_flip) {
		y = kv_h - 1 - y;
	}
	return unpack_f(texelFetch(kvt, ivec2(kx + c, y), 0));
}
