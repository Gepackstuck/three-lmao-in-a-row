shader_type sky;

uniform vec3 color_deep : source_color = vec3(0.024, 0.02, 0.066);
uniform vec3 color_violet : source_color = vec3(0.125, 0.065, 0.27);
uniform vec3 color_pink : source_color = vec3(0.58, 0.09, 0.48);
uniform vec3 color_cyan : source_color = vec3(0.055, 0.32, 0.58);
uniform vec3 color_gold : source_color = vec3(0.85, 0.55, 0.2);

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
	vec2 uv = EYEDIR.xz / max(EYEDIR.y + 0.55, 0.22);
	float angle = atan(uv.y, uv.x);
	float radius = length(uv);
	float swirl = angle + radius * 1.55 - TIME * 0.11;
	float cloud = noise(uv * 1.7 + vec2(TIME * 0.025, -TIME * 0.02));
	float waves = 0.5 + 0.5 * sin(swirl * 5.0 + cloud * 3.6);
	float ribbons = smoothstep(0.42, 0.92, waves);
	vec3 col = mix(color_deep, color_violet, 0.35 + 0.35 * smoothstep(0.0, 1.8, radius));
	col = mix(col, color_pink, ribbons * 0.5 * smoothstep(0.22, 1.65, radius));
	col = mix(col, color_cyan, smoothstep(0.2, 0.9, 1.0 - waves) * 0.3 * smoothstep(0.4, 1.8, radius));
	col += color_gold * pow(ribbons, 5.0) * 0.045 * smoothstep(0.4, 2.0, radius);
	float center_dark = smoothstep(0.0, 1.3, radius);
	col *= 0.72 + 0.28 * center_dark;
	vec2 star_cell = floor(uv * 46.0);
	float star = step(0.991, hash(star_cell + floor(TIME * 0.8) * 0.11));
	float twinkle = 0.55 + 0.45 * sin(TIME * 3.0 + hash(star_cell) * 30.0);
	col += vec3(0.9, 0.86, 1.0) * star * twinkle * 0.5;
	float dither = mod(floor(uv.x * 90.0) + floor(uv.y * 90.0), 2.0);
	col *= 1.0 - dither * 0.018;
	COLOR = col;
}
