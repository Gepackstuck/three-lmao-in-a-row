shader_type canvas_item;
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform vec4 energy_color : source_color = vec4(0.3, 0.8, 1.0, 1.0);
void fragment() {
	vec2 uv = UV;
	vec2 p = (uv - vec2(0.5)) * vec2(1.25, 1.0);
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float t = TIME * (0.8 + heat * 1.2);
	float facets = 0.53 + 0.035 * cos(angle * 6.0 + t * 0.5);
	float rim = exp(-abs(radius - facets) * 100.0);
	float orbit = pow(max(0.0, cos(angle * 3.0 - t * 2.0)), 12.0);
	float echo = exp(-abs(radius - (0.15 + fract(TIME * 0.5) * 0.54)) * 65.0) * (1.0 - fract(TIME * 0.5));
	float corners = pow(abs(uv.x - 0.5) * 2.0, 5.0);
	float rays = pow(max(0.0, cos(angle * 12.0 + t)), 30.0) * smoothstep(0.38, 0.7, radius);
	float energy = rim * (0.75 + orbit * 2.0) + exp(-abs(radius - facets) * 24.0) * 0.2 + echo * corners * 0.6 + rays * heat * 0.45;
	vec3 col = mix(energy_color.rgb, vec3(1.0, 0.93, 0.7), orbit * 0.55);
	COLOR = vec4(col, clamp(energy * heat, 0.0, 0.9));
}
