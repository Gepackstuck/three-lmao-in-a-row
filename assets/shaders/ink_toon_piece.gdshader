shader_type spatial;
render_mode unshaded, cull_back;

uniform vec3 base_color : source_color = vec3(1.0, 0.3, 0.4);
uniform vec3 shade_color : source_color = vec3(0.35, 0.05, 0.25);
uniform vec3 highlight_color : source_color = vec3(1.0, 0.94, 0.82);
uniform vec3 rim_color : source_color = vec3(0.7, 0.3, 1.0);
uniform vec3 ink_color : source_color = vec3(0.015, 0.01, 0.03);
uniform vec3 light_dir = vec3(-0.38, 0.8, 0.46);
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_strength = 0.3;

instance uniform float flash = 0.0;
instance uniform float glow = 0.0;

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 tangent = normalize(TANGENT);
	vec3 binormal = normalize(BINORMAL);
	vec3 map_normal = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	normal = normalize(
		tangent * map_normal.x * normal_strength
		+ binormal * map_normal.y * normal_strength
		+ normal * map_normal.z
	);
	vec3 view = normalize(VIEW);
	vec3 light = normalize(light_dir);
	float lit = dot(normal, light);
	float band = smoothstep(-0.24, 0.26, lit);
	float high_band = smoothstep(0.42, 0.82, lit);
	vec3 color = mix(shade_color, base_color, band);
	color = mix(color, base_color * 1.12 + vec3(0.015), high_band * 0.42);
	vec3 half_dir = normalize(light + view);
	float spec = pow(max(dot(normal, half_dir), 0.0), 46.0);
	color += highlight_color * spec * 0.42;
	float fresnel = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 2.4);
	color = mix(color, rim_color, fresnel * (0.26 + 0.24 * band));
	color += rim_color * fresnel * 0.08;
	color = mix(color, ink_color, smoothstep(0.82, 0.98, 1.0 - clamp(dot(normal, view), 0.0, 1.0)) * 0.62);
	color += base_color * glow * 0.55;
	color = mix(color, vec3(1.0, 0.98, 0.92), clamp(flash, 0.0, 1.0) * 0.92);
	ALBEDO = color;
}
