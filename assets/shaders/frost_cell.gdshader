shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = abs(UV - .5) * 2.0;
	float edge = max(p.x, p.y);
	float rim = smoothstep(.85, .96, edge);
	float cuts = step(.87, sin((UV.x + UV.y) * 95.0));
	ALBEDO = vec3(.65, .9, 1.0);
	EMISSION = vec3(.15, .35, .45) * rim;
	ALPHA = rim * (.35 + cuts * .35);
}
