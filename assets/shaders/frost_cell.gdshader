shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://assets/shaders/frost_pattern.gdshaderinc"

instance uniform float frost_seed = 1.0;

void fragment() {
	vec2 p = UV - .5;
	float grain = ice_hash(dot(floor(UV * 180.0), vec2(127.1, 311.7)) + frost_seed);
	float crystals = 0.0;
	for (int i = 0; i < 6; i++) {
		float seed = frost_seed + float(i) * 23.0;
		vec2 origin = vec2(ice_hash(seed + 4.0), ice_hash(seed + 9.0)) - .5;
		vec2 q = p - origin * .95;
		crystals = max(crystals, ice_fern(q * 1.5, seed));
		if (i < 3) {
			crystals = max(crystals, ice_crystal(q, seed));
		}
	}
	float edge = smoothstep(.28, .49, max(abs(p.x), abs(p.y)));
	float dust = clamp(.22 + grain * .13 + edge * .12 + crystals * .4, 0.0, 1.0);
	// Opaque frost covers the entire tile, including the corners under the piece.
	ALBEDO = mix(vec3(.24, .52, .68), vec3(.91, .98, 1.0), dust);
}
