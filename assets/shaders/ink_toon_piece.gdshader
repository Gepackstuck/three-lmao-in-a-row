shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 base_color : source_color = vec3(1.0, 0.3, 0.4);
uniform vec3 shade_color : source_color = vec3(0.35, 0.05, 0.25);
uniform vec3 highlight_color : source_color = vec3(1.0, 0.94, 0.82);
uniform vec3 rim_color : source_color = vec3(0.7, 0.3, 1.0);
uniform vec3 ink_color : source_color = vec3(0.015, 0.01, 0.03);
uniform vec3 light_dir = vec3(-0.35, 0.78, 0.52);

instance uniform float flash = 0.0;
instance uniform float glow = 0.0;

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	vec3 light = normalize(light_dir);
	float lit = dot(normal, light);
	float shade_mix = smoothstep(-0.2, 0.28, lit);
	vec3 color = mix(shade_color, base_color, shade_mix);
	float bright_band = smoothstep(0.35, 0.78, lit);
	color = mix(color, base_color * 1.22 + vec3(0.02), bright_band * 0.55);
	vec3 half_dir = normalize(light + view);
	float spec = pow(max(dot(normal, half_dir), 0.0), 30.0);
	color += highlight_color * spec * 0.5;
	float rim = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	float rim_glow = smoothstep(0.42, 0.82, rim);
	color = mix(color, rim_color, rim_glow * (0.34 + 0.26 * shade_mix));
	float gloss_edge = pow(rim, 2.5) * max(lit, 0.0);
	color += highlight_color * gloss_edge * 0.16;
	color = mix(color, ink_color, smoothstep(0.66, 0.87, rim));
	color += base_color * glow * 0.75;
	color = mix(color, vec3(1.0, 0.98, 0.92), clamp(flash, 0.0, 1.0));
	ALBEDO = color;
}
