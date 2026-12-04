shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Runs in the KV picture: copies one chain's new keys and values (18 layers x 512 numbers, from
// the working picture `src`) into the row of its position. Drawn once per frame per chain and band
// (6 layers per band).
uniform sampler2D src : filter_nearest;
uniform int src_row = 0;
uniform int band = 0;
uniform bool flip = false;
uniform int src_h = 0;

void fragment() {
	int x = int(FRAGCOORD.x);
	int i = (band * 6 + x / 512) * 512 + (x & 511);
	int y = src_row + (i >> 10);
	if (flip) {
		y = src_h - 1 - y;
	}
	COLOR = texelFetch(src, ivec2(i & 1023, y), 0);
}
