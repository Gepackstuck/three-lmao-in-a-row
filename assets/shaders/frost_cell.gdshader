shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void fragment() {
	vec2 p = (UV - .5) * 2.0;
	float radius = length(p);
	float grain = fract(sin(dot(floor(UV * 68.0), vec2(127.1, 311.7))) * 43758.5453);
	float dust = smoothstep(.5, .82, radius) * (1.0 - smoothstep(.85, 1.0, radius));
	ALBEDO = vec3(.7, .91, 1.0);
	ALPHA = dust * mix(.05, .28, grain);
}
