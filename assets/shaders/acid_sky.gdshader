shader_type sky;

uniform vec3 color_deep : source_color = vec3(0.018, 0.016, 0.05);
uniform vec3 color_mid : source_color = vec3(0.075, 0.042, 0.17);
uniform vec3 tint_pink : source_color = vec3(0.58, 0.1, 0.5);
uniform vec3 tint_cyan : source_color = vec3(0.07, 0.36, 0.6);
uniform vec3 tint_gold : source_color = vec3(0.75, 0.46, 0.16);
uniform vec3 tint_violet : source_color = vec3(0.36, 0.16, 0.78);
uniform float animation_speed = 0.34;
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
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) {
		value += amplitude * noise(p);
		p = turn * p * 2.02 + vec2(17.3, 9.1);
		amplitude *= 0.5;
	}
	return value;
}

mat2 rotate2d(float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return mat2(vec2(c, -s), vec2(s, c));
}

// Domain-warped ribbons: wide dark pools, luminous folds and moving ridgelines.
void sky() {
	vec2 uv = (SCREEN_UV - vec2(0.5)) * vec2(1.7, 1.0);
	uv += mouse_parallax * 0.12;
	float t = TIME * animation_speed;
	vec2 p = rotate2d(0.12 * sin(t * 0.12)) * uv * 2.4;
	vec2 q = vec2(fbm(p + vec2(t * 0.16, -t * 0.1)),
		fbm(p + vec2(5.2, 1.3) + vec2(-t * 0.12, t * 0.15)));
	vec2 r = vec2(fbm(p + q * 3.6 + vec2(1.7, 9.2) + t * 0.09),
		fbm(p + q * 3.6 + vec2(8.3, 2.8) - t * 0.11));
	float field = fbm(p + r * 3.4);
	float flow = field * 9.0 + (q.x - q.y) * 3.0;
	float ribbon = 0.5 + 0.5 * sin(flow * 3.2);
	float fold = pow(ribbon, 9.0);
	float edge = pow(ribbon, 28.0);
	float pool = smoothstep(0.28, 0.74, field);
	vec3 warm = mix(tint_pink, tint_gold, 0.2 + 0.18 * sin(t * 0.13));
	vec3 cool = mix(tint_cyan, tint_violet, 0.3 + 0.2 * sin(t * 0.17));
	vec3 ink = mix(color_deep, color_mid, pool);
	vec3 pigment = mix(cool, warm, smoothstep(0.36, 0.65, q.x + 0.12 * sin(t * 0.2)));
	vec3 col = mix(ink, pigment * 0.65, smoothstep(0.12, 0.85, ribbon) * 0.75);
	col += pigment * fold * 0.55 + mix(pigment, vec3(0.8, 0.87, 0.92), 0.4) * edge * 0.16;
	col *= 0.76 + 0.24 * smoothstep(0.0, 1.5, length(uv));
	col *= brightness * 0.68;
	COLOR = max(col, vec3(0.0));
}
