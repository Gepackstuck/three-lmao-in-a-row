shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void fragment() {
	vec2 p = abs(UV - .5);
	float corners = step(.34, min(p.x, p.y));
	float outer = max(p.x, p.y);
	float bracket = smoothstep(.43, .445, outer) * (1.0 - smoothstep(.475, .49, outer));
	ALBEDO = vec3(.8, .14, .23);
	ALPHA = corners * bracket;
}
