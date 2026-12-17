shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float lines = step(.5, fract(FRAGCOORD.y * .5));
	float edge = smoothstep(.7, 1.0, length((UV - .5) * 1.5));
	COLOR = vec4(.0, .025, .008, .07 * lines + edge * .12);
}
