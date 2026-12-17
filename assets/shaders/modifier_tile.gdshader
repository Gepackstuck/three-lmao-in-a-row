shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://assets/shaders/modifier_symbols.gdshaderinc"
#include "res://assets/shaders/frost_pattern.gdshaderinc"

uniform int kind = 1;
instance uniform float frosted = 0.0;
instance uniform float locked = 0.0;

void fragment() {
	vec2 p = UV - .5;
	vec3 accent = modifier_color(kind);
	vec3 base = vec3(.065, .075, .09);
	if (kind == 1) { base = vec3(.22, .145, .055); }
	if (kind == 2) { base = vec3(.12, .07, .065); }
	if (kind == 3) { base = modifier_spectrum(UV.x * .7) * .17 + vec3(.035); }
	if (kind == 4) { base = vec3(.07, .18, .21); }
	if (kind == 5) { base = vec3(.14, .13, .11); }
	// A single quiet inset line replaces patterns and luminous frames.
	float edge = max(abs(p.x), abs(p.y));
	float seam = smoothstep(.431, .44, edge) * (1.0 - smoothstep(.448, .458, edge));
	vec3 color = mix(base, accent * .4, seam * .45);
	if (frosted > .5) {
		float grain = ice_hash(dot(floor(UV * 170.0), vec2(17.0, 59.0)));
		float crystals = ice_fern(p * 1.4, 17.0);
		vec3 ice = mix(vec3(.35, .59, .7), vec3(.91, .98, 1.0), .3 + grain * .15 + crystals * .4);
		color = mix(ice, color, smoothstep(.39, .44, edge));
	}
	if (locked > .5) {
		// Small steel corners stay separate from the special tile finish.
		float corner = smoothstep(.38, .4, min(abs(p.x), abs(p.y)));
		color = mix(color, vec3(.3, .31, .3), corner);
	}
	ALBEDO = color;
}
