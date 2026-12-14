shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 base_color : source_color = vec3(1.0, 0.3, 0.4);
uniform vec3 shade_color : source_color = vec3(0.35, 0.05, 0.25);
uniform vec3 rim_color : source_color = vec3(0.7, 0.3, 1.0);
uniform vec3 ink_color : source_color = vec3(0.025, 0.012, 0.045);
uniform vec3 light_dir = vec3(-0.35, 0.8, 0.45);

instance uniform float flash = 0.0;
instance uniform float glow = 0.0;

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	float lit = dot(normal, normalize(light_dir));
	vec2 cell = floor(FRAGCOORD.xy * 0.5);
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 color = base_color;
	if (lit < 0.05) {
		color = mix(shade_color, base_color, 0.12);
	} else if (lit < 0.34) {
		color = mix(shade_color, base_color, checker < 0.5 ? 0.46 : 0.62);
	} else if (lit < 0.68) {
		color = mix(base_color, shade_color, 0.18);
	} else {
		color = mix(base_color, vec3(1.0, 0.97, 0.82), 0.18);
	}
	float rim = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	float rim_band = smoothstep(0.45, 0.78, rim);
	color = mix(color, rim_color, rim_band * 0.55);
	if (checker < 0.5) {
		color = mix(color, rim_color, rim_band * 0.12);
	}
	color = mix(color, ink_color, smoothstep(0.66, 0.86, rim));
	color += base_color * glow * 0.75;
	color = mix(color, vec3(1.0, 0.98, 0.9), clamp(flash, 0.0, 1.0));
	ALBEDO = color;
}
