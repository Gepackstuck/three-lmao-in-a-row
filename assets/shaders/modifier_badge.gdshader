shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never;

#include "res://assets/shaders/modifier_symbols.gdshaderinc"

uniform int kind = 1;

void fragment() {
	vec2 p = (UV - .5) * 2.0;
	float radius = length(p);
	if (radius > .94) { discard; }
	vec3 accent = modifier_color(kind);
	if (kind == 3) { accent = modifier_spectrum(UV.x); }
	// One flat, legible symbol with a dark backing, without an extra rim.
	ALBEDO = mix(vec3(.035, .045, .055), accent * .9, modifier_symbol(p * 1.05, kind));
	ALPHA = 1.0;
}
