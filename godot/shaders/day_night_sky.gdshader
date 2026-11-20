shader_type sky;
// The sky: the day panorama and the night panorama, faded into each other.
// `night` is 0 for full day and 1 for full night (day_night.gd moves it slowly).
// At night = 0 this looks exactly like the plain panorama sky it replaced.

uniform sampler2D day_sky : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D night_sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float night : hint_range(0.0, 1.0) = 0.0;

// Where the panorama wraps round (behind you) the texture coordinate jumps from 1 to 0,
// which would make a thin seam line. So the sharpness is worked out from whichever of the
// two (the coordinate, or the coordinate shifted half way round) is smooth at this pixel.
vec3 panorama(sampler2D tex, vec2 uv, vec2 dx, vec2 dy) {
	return textureGrad(tex, uv, dx, dy).rgb;
}

void sky() {
	vec2 uv = SKY_COORDS;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 shifted = vec2(fract(uv.x + 0.5), uv.y);
	vec2 dx2 = dFdx(shifted);
	vec2 dy2 = dFdy(shifted);
	if (abs(dx2.x) + abs(dy2.x) < abs(dx.x) + abs(dy.x)) {
		dx.x = dx2.x;
		dy.x = dy2.x;
	}
	// (straight up the coordinate spins round the pole: keep the sharpness sensible there)
	dx.x = clamp(dx.x, -0.0004, 0.0004);
	dy.x = clamp(dy.x, -0.0004, 0.0004);
	vec3 day_color = panorama(day_sky, uv, dx, dy);
	vec3 night_color = panorama(night_sky, uv, dx, dy);
	COLOR = mix(day_color, night_color, night);
}
