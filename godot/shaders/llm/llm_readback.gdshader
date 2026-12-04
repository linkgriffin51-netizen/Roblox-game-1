shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Copies the 3 result pixels of the model's picture (from row_a and, in case the picture comes
// out upside down, row_b) into a tiny picture that is cheap to read back.
uniform sampler2D src : filter_nearest;
uniform int row_a = 0;
uniform int row_b = 0;

void fragment() {
	int x = int(FRAGCOORD.x);
	COLOR = texelFetch(src, x < 3 ? ivec2(x, row_a) : ivec2(x - 3, row_b), 0);
}
