shader_type sky;

uniform vec3 color_deep : source_color = vec3(0.04, 0.015, 0.1);
uniform vec3 color_violet : source_color = vec3(0.28, 0.06, 0.55);
uniform vec3 color_pink : source_color = vec3(1.0, 0.06, 0.85);
uniform vec3 color_cyan : source_color = vec3(0.0, 0.85, 1.0);
uniform vec3 color_yellow : source_color = vec3(1.0, 0.9, 0.15);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x);
	float b = mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x);
	return mix(a, b, f.y);
}

void sky() {
	vec2 uv = EYEDIR.xz / max(EYEDIR.y + 0.55, 0.2);
	float angle = atan(uv.y, uv.x);
	float radius = length(uv);
	float swirl = angle + radius * 1.6 - TIME * 0.18;
	float rays = 0.5 + 0.5 * sin(swirl * 6.0 + noise(uv * 2.2 + TIME * 0.06) * 4.0);
	float bands = smoothstep(0.25, 0.85, rays);
	vec3 col = mix(color_deep, color_violet, smoothstep(0.0, 1.6, radius));
	col = mix(col, color_pink, bands * smoothstep(1.8, 0.3, radius) * 0.35);
	col = mix(col, color_cyan, smoothstep(0.65, 0.98, rays) * 0.22 * smoothstep(0.1, 1.2, radius));
	col = mix(col, color_yellow, smoothstep(0.9, 1.0, rays) * 0.08);
	float center_glow = smoothstep(1.3, 0.0, radius);
	col += color_violet * center_glow * 0.35;
	vec2 star_cell = floor(uv * 38.0);
	float star = step(0.985, hash(star_cell + floor(TIME * 1.5) * 0.13));
	col += vec3(1.0, 0.95, 0.85) * star * (0.5 + 0.5 * sin(TIME * 6.0 + hash(star_cell) * 30.0));
	float dither = mod(floor(uv.x * 80.0) + floor(uv.y * 80.0), 2.0);
	col *= 1.0 - dither * 0.035;
	COLOR = col;
}
