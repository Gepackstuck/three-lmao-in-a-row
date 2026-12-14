shader_type canvas_item;
render_mode blend_add;

uniform float hover = 0.0;
uniform vec2 mouse_uv = vec2(0.5, 0.5);
uniform float foil = 0.0;
uniform float pulse_speed = 1.4;
uniform vec4 sheen_color : source_color = vec4(1.0, 0.94, 0.78, 1.0);

void fragment() {
	float diag = UV.x * 0.72 + (1.0 - UV.y) * 0.28;
	float mouse_diag = mouse_uv.x * 0.72 + (1.0 - mouse_uv.y) * 0.28;
	float band = smoothstep(0.16, 0.0, abs(diag - mouse_diag)) * 0.055;
	float sparkle = pow(max(0.0, 1.0 - abs(diag - mouse_diag) * 4.5), 4.0) * 0.025;
	float glow = smoothstep(0.88, 0.0, distance(UV, mouse_uv)) * 0.055;
	float border = smoothstep(0.0, 0.06, UV.x) * smoothstep(0.0, 0.06, 1.0 - UV.x)
		* smoothstep(0.0, 0.06, UV.y) * smoothstep(0.0, 0.06, 1.0 - UV.y);
	float stripes = sin((UV.x + UV.y) * 14.0 + TIME * pulse_speed) * 0.5 + 0.5;
	stripes *= sin((UV.x - UV.y) * 9.0 - TIME * pulse_speed * 0.7) * 0.5 + 0.5;
	vec3 foil_rgb = 0.55 + 0.45 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + (UV.x * 0.7 + UV.y * 0.5) + TIME * 0.07));
	vec3 rgb = mix(sheen_color.rgb, mix(sheen_color.rgb, foil_rgb, 0.7), foil);
	float alpha = (band + sparkle + glow + stripes * foil * 0.05) * hover * border;
	COLOR = vec4(rgb, clamp(alpha, 0.0, 0.22));
}
