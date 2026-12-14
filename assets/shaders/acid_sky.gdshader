shader_type sky;

uniform vec3 color_deep : source_color = vec3(0.018, 0.016, 0.05);
uniform vec3 color_mid : source_color = vec3(0.075, 0.042, 0.17);
uniform vec3 tint_pink : source_color = vec3(0.58, 0.1, 0.5);
uniform vec3 tint_cyan : source_color = vec3(0.07, 0.36, 0.6);
uniform vec3 tint_gold : source_color = vec3(0.75, 0.46, 0.16);
uniform vec3 tint_violet : source_color = vec3(0.36, 0.16, 0.78);
uniform float animation_speed = 0.2;
uniform float brightness = 0.82;
uniform vec2 mouse_parallax = vec2(0.0, 0.0);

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

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amplitude * noise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		amplitude *= 0.5;
	}
	return value;
}

float blob(vec2 p, vec2 center, float radius) {
	vec2 d = (p - center) / radius;
	return exp(-dot(d, d) * 1.55);
}

void sky() {
	vec2 uv = EYEDIR.xz / max(EYEDIR.y + 0.55, 0.22);
	uv += mouse_parallax * 0.14;
	float t = TIME * animation_speed;
	vec2 flow = vec2(
		fbm(uv * 0.55 + vec2(t * 0.55, -t * 0.3)),
		fbm(uv * 0.55 + vec2(-t * 0.4, t * 0.5) + vec2(5.2, 1.3))
	);
	vec2 p = uv * 0.75 + (flow - 0.5) * 1.15;
	float radial = length(uv);
	vec3 col = mix(color_deep, color_mid, smoothstep(0.0, 2.1, radial));
	vec3 pink_color = tint_pink * (0.55 + 0.35 * sin(t * 1.3));
	col = mix(col, pink_color, blob(p, vec2(sin(t * 0.42) * 1.2, cos(t * 0.31) * 0.8 + 0.2), 1.15) * 0.62);
	vec3 cyan_color = tint_cyan * (0.55 + 0.35 * cos(t * 1.1));
	col = mix(col, cyan_color, blob(p, vec2(cos(t * 0.37 + 1.7) * 1.35, sin(t * 0.45 + 0.6) * 0.95 - 0.3), 1.25) * 0.54);
	vec3 gold_color = tint_gold * (0.5 + 0.4 * sin(t * 0.9 + 2.0));
	col = mix(col, gold_color, blob(p, vec2(sin(t * 0.29 + 2.4) * 1.5, cos(t * 0.41 + 1.2) * 1.0 + 0.5), 0.95) * 0.34);
	vec3 violet_color = tint_violet * (0.55 + 0.35 * cos(t * 1.5 + 0.4));
	col = mix(col, violet_color, blob(p, vec2(cos(t * 0.33 + 4.0) * 1.1, sin(t * 0.27 + 3.1) * 0.85), 1.35) * 0.58);
	float angle = atan(uv.y, uv.x);
	float swirl = angle + radial * 1.35 - TIME * 0.08 + flow.x * 1.8;
	float ribbon_wave = 0.5 + 0.5 * sin(swirl * 4.0 + fbm(p * 1.5 + t * 0.2) * 4.0);
	float ribbon = smoothstep(0.55, 0.92, ribbon_wave) * smoothstep(0.25, 1.6, radial);
	vec3 ribbon_color = mix(tint_cyan, tint_pink, 0.5 + 0.5 * sin(t * 0.8 + uv.x * 0.7));
	col = mix(col, ribbon_color, ribbon * 0.24);
	vec2 star_cell = floor(uv * 44.0 + vec2(t * 0.3, -t * 0.2));
	float star = step(0.992, hash(star_cell));
	float twinkle = 0.55 + 0.45 * sin(TIME * 2.6 + hash(star_cell + 3.1) * 30.0);
	col += vec3(0.85, 0.82, 1.0) * star * twinkle * 0.42;
	col *= 0.76 + 0.24 * smoothstep(0.0, 1.4, radial);
	col *= brightness + 0.05 * sin(t * 0.8);
	COLOR = max(col, vec3(0.0));
}
