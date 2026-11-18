// Shared look for the inventory orb's glass: nearly clear in the middle, bright
// and slightly rainbow-coloured at the edges (like a soap bubble), with a soft
// glow. Used by orb_glass_front and orb_glass_back.

uniform vec4 tint : source_color = vec4(0.62, 0.86, 1.0, 1.0);
uniform float base_alpha = 0.08;     // how solid the glass is face-on
uniform float edge_alpha = 0.8;      // how solid it is at the edges
uniform float fresnel_power = 2.6;   // higher = thinner bright edge
uniform float iridescence = 0.4;     // rainbow sheen at the edges
uniform float glow = 0.5;            // light the glass gives off
uniform float strength = 1.0;        // overall fade (0 = gone)

void glass(vec3 normal, vec3 view, bool back, out vec3 albedo, out float alpha, out vec3 emission) {
	float ndv = abs(dot(normalize(normal), normalize(view)));
	float f = pow(1.0 - ndv, fresnel_power);
	vec3 film = 0.5 + 0.5 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + f * 1.3 + 0.15));
	vec3 col = mix(tint.rgb, film, iridescence * f);
	alpha = mix(base_alpha, edge_alpha, f) * strength;
	if (back) {
		alpha *= 0.55;
		col *= 0.7;
	}
	albedo = col * alpha;
	emission = (tint.rgb * 0.6 + film * 0.4) * f * glow * strength * (back ? 0.5 : 1.0);
}
